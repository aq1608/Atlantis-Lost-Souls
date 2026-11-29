<#
.SYNOPSIS
    Publishes the web export (build/web) to a local orphan gh-pages branch.

.DESCRIPTION
    All git writes happen in a temporary worktree under the OS temp folder.
    The main checkout is never switched, reset or stashed, and git config is never edited.
    Nothing is pushed unless -Push is given. No force push exists in this script.

    Exit codes:
      0   ok
      1   usage error or not a git repository
      10  Export_Set violation (stray file, sub-folder or missing required file)
      11  git failure
      12  main checkout changed during the run (HEAD or git status differs)
      13  temp path guard refused to delete a folder outside the temp folder

.PARAMETER SourceDir
    Folder with the export. Default: build/web under the repository root.
.PARAMETER Branch
    Target branch. Default: gh-pages.
.PARAMETER DryRun
    Print the plan and run the Export_Set check; change nothing.
.PARAMETER Push
    After a successful commit, run "git push origin <branch>". User action; off by default.
#>
[CmdletBinding()]
param(
    [string]$SourceDir = '',
    [string]$Branch = 'gh-pages',
    [switch]$DryRun,
    [switch]$Push
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$ExportPattern = '^(\.nojekyll|index(\.[A-Za-z0-9-]+)*\.(html|js|wasm|pck|png))$'
$Required = @('index.html', 'index.js', 'index.wasm', 'index.pck')

class ScriptExit : System.Exception {
    [int]$Code
    ScriptExit([int]$code, [string]$message) : base($message) { $this.Code = $code }
}

function Stop-Script {
    param([int]$Code, [string]$Message)
    throw [ScriptExit]::new($Code, $Message)
}

function Invoke-Git {
    # Runs git in $Dir. Returns @{ ExitCode; Text }. Never throws on a non-zero exit.
    param([string]$Dir, [string[]]$GitArgs)
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $lines = & git -C $Dir @GitArgs 2>&1
        $code = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previous
    }
    $text = ($lines | ForEach-Object { "$_" }) -join "`n"
    return @{ ExitCode = $code; Text = $text.TrimEnd() }
}

function Invoke-GitChecked {
    param([string]$Dir, [string[]]$GitArgs)
    $result = Invoke-Git -Dir $Dir -GitArgs $GitArgs
    if ($result.ExitCode -ne 0) {
        Stop-Script 11 ("git {0} failed (exit {1}):`n{2}" -f ($GitArgs -join ' '), $result.ExitCode, $result.Text)
    }
    return $result.Text
}

function Resolve-Repo {
    $scriptDir = Split-Path -Parent $PSCommandPath
    $gitCmd = Get-Command git -ErrorAction SilentlyContinue
    if ($null -eq $gitCmd) { Stop-Script 1 'git was not found on PATH.' }
    $result = Invoke-Git -Dir $scriptDir -GitArgs @('rev-parse', '--show-toplevel')
    if ($result.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace($result.Text)) {
        Stop-Script 1 'This script is not inside a git repository.'
    }
    return [IO.Path]::GetFullPath($result.Text)
}

function Get-SourceFiles {
    # Returns @{ Files = list of @{Name;Length}; Violations = list of strings }.
    param([string]$Dir)
    $files = New-Object System.Collections.ArrayList
    $violations = New-Object System.Collections.ArrayList
    if (-not (Test-Path -LiteralPath $Dir -PathType Container)) {
        [void]$violations.Add("source folder not found: $Dir")
        foreach ($name in $Required) { [void]$violations.Add("missing required file: $name") }
        return @{ Files = $files; Violations = $violations }
    }
    $root = (Resolve-Path -LiteralPath $Dir).ProviderPath.TrimEnd('\', '/')
    # Enumerate from the resolved root so item paths and $root use the same form (8.3 short vs long names).
    # Build relative names by walking, not by prefix length: the temp path may mix 8.3 short and long forms.
    $items = New-Object System.Collections.ArrayList
    $queue = New-Object System.Collections.Queue
    $queue.Enqueue(@{ Path = $root; Prefix = '' })
    while ($queue.Count -gt 0) {
        $node = $queue.Dequeue()
        foreach ($child in @(Get-ChildItem -LiteralPath $node.Path -Force)) {
            $rel = $node.Prefix + $child.Name
            [void]$items.Add(@{ Item = $child; Relative = $rel })
            if ($child.PSIsContainer) { $queue.Enqueue(@{ Path = $child.FullName; Prefix = $rel + '/' }) }
        }
    }
    foreach ($entry in $items) {
        $item = $entry.Item
        $relative = $entry.Relative
        if ($item.PSIsContainer) {
            [void]$violations.Add("sub-folder not allowed: $relative")
        }
        elseif ($relative.Contains('/')) {
            [void]$violations.Add("file inside a sub-folder: $relative")
        }
        elseif ($relative -cnotmatch $ExportPattern) {
            [void]$violations.Add("not in the Export_Set: $relative")
        }
        else {
            [void]$files.Add(@{ Name = $relative; Length = $item.Length; Path = $item.FullName })
        }
    }
    $present = @($files | ForEach-Object { $_.Name })
    foreach ($name in $Required) {
        if ($present -cnotcontains $name) { [void]$violations.Add("missing required file: $name") }
    }
    return @{ Files = $files; Violations = $violations }
}

function Get-SourceStamp {
    param([string]$Repo)
    $hash = Invoke-GitChecked -Dir $Repo -GitArgs @('rev-parse', '--short', 'HEAD')
    $head = Invoke-GitChecked -Dir $Repo -GitArgs @('rev-parse', 'HEAD')
    $porcelain = Invoke-GitChecked -Dir $Repo -GitArgs @('status', '--porcelain')
    $label = $hash
    if (-not [string]::IsNullOrEmpty($porcelain)) { $label = "$hash-dirty" }
    return @{ Label = $label; Head = $head; Porcelain = $porcelain }
}

function Test-BranchExists {
    param([string]$Repo, [string]$Name)
    $result = Invoke-Git -Dir $Repo -GitArgs @('rev-parse', '--verify', '--quiet', "refs/heads/$Name")
    return ($result.ExitCode -eq 0)
}

function Show-Plan {
    param($Source, [string]$Message, [bool]$BranchExists, [string]$Dir)
    Write-Host "Source folder : $Dir"
    Write-Host ("Target branch : {0} ({1})" -f $Branch, $(if ($BranchExists) { 'exists' } else { 'will be created as orphan' }))
    Write-Host "Planned commit: $Message"
    Write-Host 'Files to publish:'
    foreach ($f in $Source.Files) {
        Write-Host ("  {0,-40} {1,12:N0} bytes" -f $f.Name, $f.Length)
    }
    Write-Host '  .nojekyll (written by the script)'
}

function Assert-TempPath {
    param([string]$Path)
    $temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
    $full = [IO.Path]::GetFullPath($Path)
    if (-not $full.StartsWith($temp, [StringComparison]::OrdinalIgnoreCase) -or $full.Length -le $temp.Length) {
        Stop-Script 13 "Refusing to delete '$full': it is not inside the temp folder '$temp'."
    }
}

function New-Worktree {
    param([string]$Repo, [bool]$BranchExists)
    $path = Join-Path ([IO.Path]::GetTempPath()) ("ps1-pages-" + [guid]::NewGuid().ToString('N'))
    Assert-TempPath $path
    if ($BranchExists) {
        [void](Invoke-GitChecked -Dir $Repo -GitArgs @('worktree', 'add', $path, $Branch))
    }
    else {
        [void](Invoke-GitChecked -Dir $Repo -GitArgs @('worktree', 'add', '--detach', $path))
        [void](Invoke-GitChecked -Dir $path -GitArgs @('checkout', '--orphan', $Branch))
        [void](Invoke-GitChecked -Dir $path -GitArgs @('rm', '-rf', '--quiet', '.'))
    }
    return $path
}

function Sync-Files {
    param([string]$Worktree, $Source)
    Assert-TempPath $Worktree
    $existing = @(Get-ChildItem -LiteralPath $Worktree -Force | Where-Object { $_.Name -ne '.git' })
    foreach ($item in $existing) {
        Remove-Item -LiteralPath $item.FullName -Recurse -Force
    }
    foreach ($f in $Source.Files) {
        Copy-Item -LiteralPath $f.Path -Destination (Join-Path $Worktree $f.Name) -Force
    }
    [IO.File]::WriteAllBytes((Join-Path $Worktree '.nojekyll'), (New-Object byte[] 0))
    [void](Invoke-GitChecked -Dir $Worktree -GitArgs @('add', '-A'))
}

function Save-Commit {
    # Returns $true when a commit was made, $false when up to date.
    param([string]$Worktree, [string]$Message)
    $diff = Invoke-Git -Dir $Worktree -GitArgs @('diff', '--cached', '--quiet')
    if ($diff.ExitCode -eq 0) {
        $hasHead = Invoke-Git -Dir $Worktree -GitArgs @('rev-parse', '--verify', '--quiet', 'HEAD')
        if ($hasHead.ExitCode -eq 0) {
            Write-Host "Branch $Branch is up to date. No commit created."
            return $false
        }
    }
    elseif ($diff.ExitCode -ne 1) {
        Stop-Script 11 "git diff --cached failed (exit $($diff.ExitCode)): $($diff.Text)"
    }
    [void](Invoke-GitChecked -Dir $Worktree -GitArgs @('commit', '--quiet', '-m', $Message))
    Write-Host "Committed to ${Branch}: $Message"
    return $true
}

function Remove-Worktree {
    param([string]$Repo, [string]$Worktree)
    if ([string]::IsNullOrEmpty($Worktree)) { return }
    Assert-TempPath $Worktree
    [void](Invoke-Git -Dir $Repo -GitArgs @('worktree', 'remove', '--force', $Worktree))
    if (Test-Path -LiteralPath $Worktree) {
        Remove-Item -LiteralPath $Worktree -Recurse -Force -ErrorAction SilentlyContinue
    }
    [void](Invoke-Git -Dir $Repo -GitArgs @('worktree', 'prune'))
}

function Test-MainTreeUnchanged {
    param([string]$Repo, $Before)
    $head = Invoke-GitChecked -Dir $Repo -GitArgs @('rev-parse', 'HEAD')
    $porcelain = Invoke-GitChecked -Dir $Repo -GitArgs @('status', '--porcelain')
    if ($head -ne $Before.Head -or $porcelain -ne $Before.Porcelain) {
        Stop-Script 12 'The main checkout changed during the run (HEAD or git status differs).'
    }
}

function Push-Branch {
    param([string]$Repo)
    Write-Host "Pushing $Branch to origin..."
    [void](Invoke-GitChecked -Dir $Repo -GitArgs @('push', 'origin', $Branch))
    Write-Host 'Pushed. Enabling GitHub Pages in the repository settings is a manual step.'
}

function Invoke-Publish {
    $repo = Resolve-Repo
    $gitVersion = (Invoke-Git -Dir $repo -GitArgs @('--version')).Text
    Write-Host "PowerShell $($PSVersionTable.PSVersion); $gitVersion"

    $dir = $SourceDir
    if ([string]::IsNullOrWhiteSpace($dir)) { $dir = Join-Path $repo 'build/web' }
    $source = Get-SourceFiles -Dir $dir
    $stamp = Get-SourceStamp -Repo $repo
    $message = "Publish web build from $($stamp.Label)"
    $branchExists = Test-BranchExists -Repo $repo -Name $Branch
    Show-Plan -Source $source -Message $message -BranchExists $branchExists -Dir $dir

    if ($source.Violations.Count -gt 0) {
        Write-Host 'Export_Set violations:'
        foreach ($v in $source.Violations) { Write-Host "  $v" }
        Stop-Script 10 'The source folder does not match the Export_Set. Nothing was changed in git.'
    }
    if ($DryRun) {
        Write-Host 'Dry run: nothing changed.'
        return
    }

    $worktree = ''
    try {
        $worktree = New-Worktree -Repo $repo -BranchExists $branchExists
        Sync-Files -Worktree $worktree -Source $source
        [void](Save-Commit -Worktree $worktree -Message $message)
    }
    finally {
        Remove-Worktree -Repo $repo -Worktree $worktree
    }
    Test-MainTreeUnchanged -Repo $repo -Before $stamp
    if ($Push) { Push-Branch -Repo $repo }
    else { Write-Host "Not pushed. Pushing $Branch and enabling Pages are your steps." }
}

try {
    Invoke-Publish
    exit 0
}
catch [ScriptExit] {
    Write-Host ("ERROR: " + $_.Exception.Message)
    exit $_.Exception.Code
}
catch {
    Write-Host ("ERROR: " + $_.Exception.Message)
    exit 11
}
