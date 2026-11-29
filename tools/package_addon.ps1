<#
.SYNOPSIS
    Builds build/ps1_resurrect-<version>.zip from game/addons/ps1_resurrect only.

.DESCRIPTION
    Reads the version from plugin.cfg, refuses to package when the root LICENSE or any addon text file
    still holds the placeholder '<YOUR NAME>' or an email address, writes the zip with forward-slash
    entry names under addons/ps1_resurrect/, verifies the entry list and prints count, size and SHA-256.
    Downloads nothing and needs no Godot. Works on Windows PowerShell 5.1 and PowerShell 7.

    Exit codes:
      0  ok
      1  usage problem: addon folder, plugin.cfg, version or LICENSE missing, unsafe output path
      2  entry verification failed (wrong prefix, game code, tests, gdUnit4, reports, .godot, backslash)
      7  holder check failed: '<YOUR NAME>' or an email address found (file and line are printed)

.PARAMETER AddonDir
    Addon folder to package. Default: game/addons/ps1_resurrect in the repository.

.PARAMETER LicensePath
    Root LICENSE file to scan. Default: LICENSE in the repository root.
#>
[CmdletBinding()]
param(
    [string]$AddonDir = '',
    [string]$LicensePath = ''
)

$ErrorActionPreference = 'Stop'

$EntryPrefix = 'addons/ps1_resurrect/'
$TextExtensions = @('.gd', '.md', '.cfg', '.tscn', '.tres', '.gdshader', '.gdshaderinc')
$EmailPattern = '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+'
$PlaceholderText = '<YOUR NAME>'
$ForbiddenInEntry = @('lost_souls', 'tests/', 'gdUnit4', 'reports', '.godot/')

$RepoRoot = Split-Path -Parent $PSScriptRoot
if (-not $AddonDir) { $AddonDir = Join-Path $RepoRoot 'game\addons\ps1_resurrect' }
if (-not $LicensePath) { $LicensePath = Join-Path $RepoRoot 'LICENSE' }
$BuildDir = Join-Path $RepoRoot 'build'


function Stop-Script {
    param([int]$Code, [string]$Message)
    if ($Message) {
        if ($Code -eq 0) { Write-Host $Message } else { [Console]::Error.WriteLine($Message) }
    }
    exit $Code
}


function Get-AddonVersion {
    param([string]$Dir)
    $cfg = Join-Path $Dir 'plugin.cfg'
    if (-not (Test-Path -LiteralPath $cfg -PathType Leaf)) {
        Stop-Script 1 ("plugin.cfg not found: {0}" -f $cfg)
    }
    $text = [System.IO.File]::ReadAllText($cfg)
    $m = [regex]::Match($text, '(?m)^\s*version\s*=\s*"([0-9A-Za-z.\-+]+)"')
    if (-not $m.Success) { Stop-Script 1 ("No version in {0}" -f $cfg) }
    return $m.Groups[1].Value
}


function Get-ScanFiles {
    param([string]$Dir, [string]$License)
    $files = New-Object System.Collections.Generic.List[string]
    $files.Add($License)
    $all = Get-ChildItem -LiteralPath $Dir -Recurse -File
    foreach ($f in $all) {
        $ext = $f.Extension.ToLowerInvariant()
        if (($TextExtensions -contains $ext) -or ($f.Name -eq 'LICENSE')) {
            $files.Add($f.FullName)
        }
    }
    return $files
}


function Test-Holder {
    param([string]$Dir, [string]$License)
    $hits = 0
    foreach ($path in (Get-ScanFiles -Dir $Dir -License $License)) {
        $lines = [System.IO.File]::ReadAllLines($path)
        for ($i = 0; $i -lt $lines.Length; $i++) {
            $line = $lines[$i]
            $bad = $line.Contains($PlaceholderText) -or [regex]::IsMatch($line, $EmailPattern)
            if ($bad) {
                $hits++
                [Console]::Error.WriteLine(("{0}:{1}: placeholder or email address" -f $path, ($i + 1)))
            }
        }
    }
    if ($hits -gt 0) {
        Stop-Script 7 ("Holder check failed: {0} line(s). Zip not written." -f $hits)
    }
    Write-Host 'Holder check: ok (no placeholder, no email address)'
}


function Get-EntryList {
    param([string]$Dir)
    $root = (Resolve-Path -LiteralPath $Dir).ProviderPath.TrimEnd('\', '/')
    $entries = @()
    $files = Get-ChildItem -LiteralPath $root -Recurse -File | Sort-Object FullName
    foreach ($f in $files) {
        $rel = $f.FullName.Substring($root.Length).TrimStart('\', '/').Replace('\', '/')
        $entries += [pscustomobject]@{ Name = ($EntryPrefix + $rel); Path = $f.FullName }
    }
    return $entries
}


function Test-Entries {
    param([object[]]$Entries)
    if ($Entries.Count -eq 0) { Stop-Script 2 'No files to package.' }
    foreach ($e in $Entries) {
        $n = [string]$e.Name
        if (-not $n.StartsWith($EntryPrefix)) { Stop-Script 2 ("Entry without prefix: {0}" -f $n) }
        if ($n.Contains('\')) { Stop-Script 2 ("Backslash in entry name: {0}" -f $n) }
        $tail = $n.Substring($EntryPrefix.Length)
        foreach ($frag in $ForbiddenInEntry) {
            if ($tail.Contains($frag)) {
                Stop-Script 2 ("Forbidden fragment '{0}' in entry: {1}" -f $frag, $n)
            }
        }
    }
}


function Write-Zip {
    param([object[]]$Entries, [string]$ZipPath)
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if (Test-Path -LiteralPath $ZipPath) { Remove-Item -LiteralPath $ZipPath -Force }
    $zip = [System.IO.Compression.ZipFile]::Open($ZipPath, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($e in $Entries) {
            $entry = $zip.CreateEntry([string]$e.Name, [System.IO.Compression.CompressionLevel]::Optimal)
            $out = $entry.Open()
            try {
                $in = [System.IO.File]::OpenRead([string]$e.Path)
                try { $in.CopyTo($out) } finally { $in.Dispose() }
            } finally { $out.Dispose() }
        }
    } finally { $zip.Dispose() }
}


function Test-ZipNames {
    param([string]$ZipPath)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [System.IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        $names = @($zip.Entries | ForEach-Object { $_.FullName })
    } finally { $zip.Dispose() }
    $objs = @($names | ForEach-Object { [pscustomobject]@{ Name = $_; Path = '' } })
    Test-Entries -Entries $objs
    return $names.Count
}


function Main {
    Write-Host ("PowerShell: {0}" -f $PSVersionTable.PSVersion)
    if (-not (Test-Path -LiteralPath $AddonDir -PathType Container)) {
        Stop-Script 1 ("Addon folder not found: {0}" -f $AddonDir)
    }
    if (-not (Test-Path -LiteralPath $LicensePath -PathType Leaf)) {
        Stop-Script 1 ("LICENSE not found: {0}" -f $LicensePath)
    }
    $version = Get-AddonVersion -Dir $AddonDir
    Write-Host ("Addon version: {0}" -f $version)

    Test-Holder -Dir $AddonDir -License $LicensePath

    $entries = Get-EntryList -Dir $AddonDir
    Test-Entries -Entries $entries

    if (-not (Test-Path -LiteralPath $BuildDir)) { New-Item -ItemType Directory -Path $BuildDir | Out-Null }
    $zipPath = Join-Path $BuildDir ("ps1_resurrect-{0}.zip" -f $version)
    Write-Zip -Entries $entries -ZipPath $zipPath
    $count = Test-ZipNames -ZipPath $zipPath

    $size = (Get-Item -LiteralPath $zipPath).Length
    $hash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash
    Write-Host ("Zip:     {0}" -f $zipPath)
    Write-Host ("Entries: {0}" -f $count)
    Write-Host ("Size:    {0} bytes" -f $size)
    Write-Host ("SHA-256: {0}" -f $hash)
    Stop-Script 0 'Addon package ok.'
}

Main
