<#
.SYNOPSIS
    Imports and exports the Web preset of the game, checks the result and zips it.

.DESCRIPTION
    Single-threaded Godot 4.7.2 web export. Downloads nothing and installs nothing.
    Works on Windows PowerShell 5.1 and PowerShell 7.

    Exit codes:
      0  ok
      1  usage problem: Godot missing or wrong version, unsafe output path
      2  export templates missing (Template_Check)
      3  Godot import or export failed
      4  a required output file is missing
      5  pack scan found a forbidden path fragment
      6  size budget exceeded
      8  main scene missing: run/main_scene unset or not an existing file

.PARAMETER Godot
    Path to the Godot 4.7.2 stable executable. Falls back to $env:GODOT_PATH.

.PARAMETER SkipZip
    Do not create build/atlantis-lost-souls-web.zip.

.PARAMETER ProjectFile
    Path to project.godot checked by the main scene guard. Default: game/project.godot.
    The res:// root is the folder that holds this file. Used to test exit 8 on temp copies.

.PARAMETER TemplateRoot
    Folder that holds the export template version folders.
    Default: %APPDATA%\Godot\export_templates
#>
[CmdletBinding()]
param(
    [string]$Godot = '',
    [switch]$SkipZip,
    [string]$TemplateRoot = '',
    [string]$ProjectFile = ''
)

$ErrorActionPreference = 'Stop'

$ExpectedVersion = '4.7.2.stable'
$TemplateFile = 'web_nothreads_release.zip'
$RequiredFiles = @('index.html', 'index.js', 'index.wasm', 'index.pck')
$ForbiddenFragments = @('gdUnit4', 'res://tests', 'reports/', 'ps1_resurrect/demo')
$BudgetTotalMB = 50
$BudgetPckMB = 8
$BudgetZipMB = 15

$RepoRoot = Split-Path -Parent $PSScriptRoot
$BuildDir = Join-Path $RepoRoot 'build'
$WebDir = Join-Path $BuildDir 'web'
$ZipPath = Join-Path $BuildDir 'atlantis-lost-souls-web.zip'
$LogPath = Join-Path $BuildDir 'export_web.log'


function Stop-Script {
    param([int]$Code, [string]$Message)
    if ($Message) {
        if ($Code -eq 0) { Write-Host $Message } else { [Console]::Error.WriteLine($Message) }
    }
    exit $Code
}


function Test-MainScene {
    param([string]$Path)
    if (-not $Path) { $Path = Join-Path (Join-Path $RepoRoot 'game') 'project.godot' }
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        Stop-Script 8 ("Project file not found: {0}. run/main_scene cannot be checked." -f $Path)
    }
    $root = Split-Path -Parent ([IO.Path]::GetFullPath($Path))
    $inApp = $false
    $scene = $null
    foreach ($line in Get-Content -LiteralPath $Path) {
        if ($line -match '^\s*\[(.+)\]\s*$') { $inApp = ($Matches[1] -eq 'application'); continue }
        if ($inApp -and $line -match '^\s*run/main_scene\s*=\s*"(.+)"\s*$') { $scene = $Matches[1] }
    }
    if (-not $scene) {
        Stop-Script 8 ("run/main_scene is not set in [application] of {0}. The exported page would not start the game." -f $Path)
    }
    $rel = $scene -replace '^res://', ''
    if (($scene -notmatch '^res://') -or -not (Test-Path -LiteralPath (Join-Path $root $rel) -PathType Leaf)) {
        Stop-Script 8 ("run/main_scene in {0} names '{1}', which is not a file under {2}" -f $Path, $scene, $root)
    }
    Write-Host ("Main scene: {0}" -f $scene)
}


function Resolve-Godot {
    param([string]$Path)
    if (-not $Path) { $Path = $env:GODOT_PATH }
    if (-not $Path) {
        Stop-Script 1 'Godot path not set. Pass -Godot <path> or set the GODOT_PATH environment variable.'
    }
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        Stop-Script 1 ("Godot executable not found: {0}" -f $Path)
    }
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $found = (& $Path --version 2>&1 | Out-String).Trim()
    } finally {
        $ErrorActionPreference = $previous
    }
    if (-not $found.StartsWith($ExpectedVersion)) {
        Stop-Script 1 ("Godot version must start with {0}. Found: {1}" -f $ExpectedVersion, $found)
    }
    Write-Host ("Godot:      {0}" -f $found)
    return $Path
}


function Test-Templates {
    param([string]$Root)
    if (-not $Root) {
        if (-not $env:APPDATA) {
            Stop-Script 1 'APPDATA is not set. Pass -TemplateRoot <path>.'
        }
        $Root = Join-Path $env:APPDATA 'Godot\export_templates'
    }
    $expected = Join-Path (Join-Path $Root $ExpectedVersion) $TemplateFile
    if (Test-Path -LiteralPath $expected -PathType Leaf) {
        Write-Host ("Templates:  {0}" -f $expected)
        return
    }
    $lines = @("Export template file not found: $expected")
    $versions = @()
    if (Test-Path -LiteralPath $Root -PathType Container) {
        $versions = @(Get-ChildItem -LiteralPath $Root -Directory | ForEach-Object { $_.Name })
    }
    if ($versions.Count -gt 0) {
        $lines += ('Template versions found under {0}: {1}' -f $Root, ($versions -join ', '))
    } else {
        $lines += ('No template version folders found under {0}.' -f $Root)
    }
    $lines += Get-TemplateInstructions
    Stop-Script 2 ($lines -join [Environment]::NewLine)
}


function Get-TemplateInstructions {
    return @(
        'Godot 4.7.2 web export templates are not installed. The Agent does not install them.',
        'Do this once, in the Godot 4.7.2 editor:',
        '  Editor > Manage Export Templates > Download and Install',
        '  (or: Install From File, using Godot_v4.7.2-stable_export_templates.tpz',
        '   from the official Godot 4.7.2 release page)',
        'Then check the download against the checksum listed for it in SHA512-SUMS.txt',
        'on the same release page.',
        'Expected file: %APPDATA%\Godot\export_templates\4.7.2.stable\web_nothreads_release.zip',
        'After installing, run this script again.'
    )
}


function Clear-WebOutput {
    $buildFull = [IO.Path]::GetFullPath($BuildDir).TrimEnd('\', '/')
    $webFull = [IO.Path]::GetFullPath($WebDir).TrimEnd('\', '/')
    $repoFull = [IO.Path]::GetFullPath($RepoRoot).TrimEnd('\', '/')
    $sep = [IO.Path]::DirectorySeparatorChar
    $underRepo = $webFull.StartsWith($repoFull + $sep, [StringComparison]::OrdinalIgnoreCase)
    $isWeb = $webFull.EndsWith($sep + 'build' + $sep + 'web', [StringComparison]::OrdinalIgnoreCase)
    $underBuild = $webFull.StartsWith($buildFull + $sep, [StringComparison]::OrdinalIgnoreCase)
    if (-not ($underRepo -and $isWeb -and $underBuild)) {
        Stop-Script 1 ("Refusing to clear unexpected path: {0}" -f $webFull)
    }
    if (-not (Test-Path -LiteralPath $webFull)) {
        New-Item -ItemType Directory -Path $webFull | Out-Null
        return
    }
    Get-ChildItem -LiteralPath $webFull -Force | Remove-Item -Recurse -Force
}


function Invoke-GodotStep {
    param([string]$GodotPath, [string[]]$GodotArgs, [string]$Label)
    Write-Host ("Running:    {0}" -f $Label)
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $outFile = [IO.Path]::GetTempFileName()
    $errFile = [IO.Path]::GetTempFileName()
    try {
        # Start-Process -Wait: the Godot GUI exe returns at once when called with &.
        $quoted = @($GodotArgs | ForEach-Object { '"' + $_ + '"' })
        $proc = Start-Process -FilePath $GodotPath -ArgumentList $quoted -Wait -PassThru -NoNewWindow `
            -RedirectStandardOutput $outFile -RedirectStandardError $errFile
        $code = $proc.ExitCode
        $text = @(Get-Content -LiteralPath $outFile) + @(Get-Content -LiteralPath $errFile)
    } finally {
        $ErrorActionPreference = $previous
        Remove-Item -LiteralPath $outFile, $errFile -Force -ErrorAction SilentlyContinue
    }
    $text = @($text | ForEach-Object { $_.ToString() })
    Add-Content -LiteralPath $LogPath -Value ("=== {0} (exit {1}) ===" -f $Label, $code)
    Add-Content -LiteralPath $LogPath -Value $text
    if ($code -ne 0) {
        $tail = $text | Select-Object -Last 40
        Stop-Script 3 (("{0} failed with exit code {1}. Last 40 lines:" -f $Label, $code) + [Environment]::NewLine + ($tail -join [Environment]::NewLine))
    }
}


function Invoke-Export {
    param([string]$GodotPath)
    $gameDir = Join-Path $RepoRoot 'game'
    if (-not (Test-Path -LiteralPath $BuildDir)) {
        New-Item -ItemType Directory -Path $BuildDir | Out-Null
    }
    Set-Content -LiteralPath $LogPath -Value ("export_web.ps1 log, {0}" -f (Get-Date -Format 's'))
    Invoke-GodotStep $GodotPath @('--headless', '--path', $gameDir, '--import') 'godot --import'
    $exportArgs = @('--headless', '--path', $gameDir, '--export-release', 'Web', '../build/web/index.html')
    Invoke-GodotStep $GodotPath $exportArgs 'godot --export-release Web'
}


function Test-Output {
    $missing = @($RequiredFiles | Where-Object { -not (Test-Path -LiteralPath (Join-Path $WebDir $_) -PathType Leaf) })
    if ($missing.Count -gt 0) {
        $tail = @(Get-Content -LiteralPath $LogPath | Select-Object -Last 40)
        $msg = "Missing export output: {0}. Last 40 lines of Godot output:" -f ($missing -join ', ')
        Stop-Script 4 ($msg + [Environment]::NewLine + ($tail -join [Environment]::NewLine))
    }
    Write-Host 'Output:     all required files present'
}


function Test-PackContents {
    $bytes = [IO.File]::ReadAllBytes((Join-Path $WebDir 'index.pck'))
    $text = [Text.Encoding]::GetEncoding(28591).GetString($bytes)
    # project.binary keeps the editor_plugins/enabled setting as a string. It is a setting,
    # not a packed file, so remove exactly that string before the scan.
    $text = $text.Replace('res://addons/gdUnit4/plugin.cfg', '')
    $hits = @($ForbiddenFragments | Where-Object { $text.IndexOf($_, [StringComparison]::Ordinal) -ge 0 })
    if ($hits.Count -gt 0) {
        Stop-Script 5 ("index.pck contains forbidden path fragments: {0}" -f ($hits -join ', '))
    }
    Write-Host 'Pack scan:  clean'
}


function Write-NoJekyll {
    $path = Join-Path $WebDir '.nojekyll'
    [IO.File]::WriteAllBytes($path, [byte[]]@())
}


function New-ItchZip {
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if (Test-Path -LiteralPath $ZipPath) { Remove-Item -LiteralPath $ZipPath -Force }
    $webFull = [IO.Path]::GetFullPath($WebDir).TrimEnd('\', '/')
    $files = Get-ChildItem -LiteralPath $webFull -Recurse -File -Force | Where-Object { $_.Name -ne '.nojekyll' }
    $zip = [IO.Compression.ZipFile]::Open($ZipPath, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($file in $files) {
            $relative = $file.FullName.Substring($webFull.Length + 1).Replace('\', '/')
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $zip, $file.FullName, $relative, [IO.Compression.CompressionLevel]::Optimal)
        }
    } finally {
        $zip.Dispose()
    }
}


function Measure-Budget {
    param([bool]$HasZip)
    $webFull = [IO.Path]::GetFullPath($WebDir).TrimEnd('\', '/')
    $files = @(Get-ChildItem -LiteralPath $webFull -Recurse -File -Force)
    $rows = $files | ForEach-Object {
        [pscustomobject]@{
            File = $_.FullName.Substring($webFull.Length + 1).Replace('\', '/')
            SizeMB = [math]::Round($_.Length / 1MB, 2)
        }
    }
    $rows | Sort-Object SizeMB -Descending | Format-Table -AutoSize | Out-String | Write-Host
    $totalMB = ($files | Measure-Object -Property Length -Sum).Sum / 1MB
    $pckMB = (Get-Item -LiteralPath (Join-Path $WebDir 'index.pck')).Length / 1MB
    Write-Host ("Total:      {0:N2} MB (limit {1})" -f $totalMB, $BudgetTotalMB)
    Write-Host ("index.pck:  {0:N2} MB (limit {1})" -f $pckMB, $BudgetPckMB)
    $over = @()
    if ($totalMB -gt $BudgetTotalMB) { $over += 'total' }
    if ($pckMB -gt $BudgetPckMB) { $over += 'index.pck' }
    if ($HasZip) {
        $zipMB = (Get-Item -LiteralPath $ZipPath).Length / 1MB
        Write-Host ("Itch zip:   {0:N2} MB (provisional limit {1})" -f $zipMB, $BudgetZipMB)
        if ($zipMB -gt $BudgetZipMB) { $over += 'zip' }
    }
    if ($over.Count -gt 0) {
        Stop-Script 6 ("Size budget exceeded: {0}. Report the largest files; do not shrink assets without approval." -f ($over -join ', '))
    }
}


function Main {
    Write-Host ("PowerShell: {0}" -f $PSVersionTable.PSVersion)
    Test-MainScene $ProjectFile
    $godotPath = Resolve-Godot $Godot
    Test-Templates $TemplateRoot
    Clear-WebOutput
    Invoke-Export $godotPath
    Test-Output
    Test-PackContents
    Write-NoJekyll
    if (-not $SkipZip) { New-ItchZip }
    Measure-Budget (-not $SkipZip)
    Write-Host 'Done. The export ran headless; it proves nothing about shader compilation in a browser.'
    exit 0
}

Main
