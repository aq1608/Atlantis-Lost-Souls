<#
.SYNOPSIS
    Proves the ps1_resurrect addon zip works in an empty Godot project.

.DESCRIPTION
    Runs tools/package_addon.ps1, builds a temporary project under the OS temp folder, unpacks the zip
    into it, imports it twice (headless), then runs tools/addon_smoke/smoke_check.gd in 'register' mode
    (PS1Globals.register_missing, expects 12) and 'verify' mode (PS1Viewport + PS1Settings.apply_to, demo
    scenes and shaders load). With -Windowed it also opens the project once with the OpenGL 3 driver for
    60 frames and scans the output for shader and script errors. The temp folder is always removed.
    Never touches game/. Downloads nothing. Works on Windows PowerShell 5.1 and PowerShell 7.

    CAVEAT: a headless pass uses the dummy renderer and cannot compile shaders. Only the -Windowed pass
    (needs a GPU session) can show shader compile errors. Without it, shader compilation is NOT VERIFIED.

    Exit codes:
      0  ok
      1  usage problem: Godot missing or wrong version, zip or smoke_check.gd missing
      3  Godot import failed (non-zero exit or script error text)
      4  register or verify mode failed (exit code, missing marker or SCRIPT ERROR text)
      5  windowed pass failed (exit code or error text found)
      6  package_addon.ps1 failed (its exit code is printed)
      9  temp-path guard refused to delete the temp folder (nothing is deleted)

.PARAMETER Godot
    Path to the Godot 4.7.2 stable executable. Falls back to $env:GODOT_PATH.

.PARAMETER Windowed
    Also run the windowed OpenGL 3 pass (60 frames). Needs a GPU session.
#>
[CmdletBinding()]
param(
    [string]$Godot = '',
    [switch]$Windowed
)

$ErrorActionPreference = 'Stop'

$ExpectedVersion = '4.7.2.stable'
$ExpectedGlobals = 12
$WindowedFrames = 60
$ScanPatterns = @('SHADER ERROR', 'Shader global', 'does not exist', 'SCRIPT ERROR', 'Parse Error')
$ProjectName = 'PS1 Addon Smoke'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$CheckScript = Join-Path $PSScriptRoot 'addon_smoke\smoke_check.gd'
$PackageScript = Join-Path $PSScriptRoot 'package_addon.ps1'
$AddonCfg = Join-Path $RepoRoot 'game\addons\ps1_resurrect\plugin.cfg'

$ProjectText = @'
config_version=5

[application]
config/name="PS1 Addon Smoke"
config/features=PackedStringArray("4.7", "GL Compatibility")
run/main_scene="res://smoke_scene.tscn"

[rendering]
renderer/rendering_method="gl_compatibility"
'@

$SceneText = @'
[gd_scene load_steps=5 format=3]

[ext_resource type="PackedScene" path="res://addons/ps1_resurrect/nodes/ps1_viewport.tscn" id="1_viewport"]
[ext_resource type="Shader" path="res://addons/ps1_resurrect/shaders/ps1_surface.gdshader" id="2_shader"]

[sub_resource type="ShaderMaterial" id="ShaderMaterial_smoke"]
shader = ExtResource("2_shader")

[sub_resource type="BoxMesh" id="BoxMesh_smoke"]

[node name="SmokeScene" type="Node3D"]

[node name="Camera3D" type="Camera3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 3)

[node name="Mesh" type="MeshInstance3D" parent="."]
mesh = SubResource("BoxMesh_smoke")
surface_material_override/0 = SubResource("ShaderMaterial_smoke")

[node name="PS1Viewport" parent="." instance=ExtResource("1_viewport")]
'@


function Stop-Script {
    param([int]$Code, [string]$Message)
    if ($Message) {
        if ($Code -eq 0) { Write-Host $Message } else { [Console]::Error.WriteLine($Message) }
    }
    exit $Code
}


function Invoke-GodotRaw {
    # Returns @{ Code = <int>; Text = <string[]> }. Start-Process -Wait because the GUI exe returns at once with &.
    param([string]$GodotPath, [string[]]$GodotArgs)
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $outFile = [IO.Path]::GetTempFileName()
    $errFile = [IO.Path]::GetTempFileName()
    try {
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
    return @{ Code = $code; Text = $text }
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
    $r = Invoke-GodotRaw -GodotPath $Path -GodotArgs @('--version')
    $found = (($r.Text -join ' ')).Trim()
    if (-not $found.StartsWith($ExpectedVersion)) {
        Stop-Script 1 ("Expected Godot {0}, found '{1}'" -f $ExpectedVersion, $found)
    }
    Write-Host ("Godot:      {0}" -f $found)
    return $Path
}


function Get-ScanHits {
    param([string[]]$Text, [string[]]$Patterns)
    $hits = @()
    foreach ($line in $Text) {
        foreach ($p in $Patterns) {
            if ($line.IndexOf($p, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $hits += $line; break }
        }
    }
    return $hits
}


function Show-Tail {
    param([string[]]$Text)
    $tail = $Text | Select-Object -Last 40
    [Console]::Error.WriteLine(($tail -join [Environment]::NewLine))
}


function Invoke-Package {
    if (-not (Test-Path -LiteralPath $PackageScript -PathType Leaf)) {
        Stop-Script 1 ("package_addon.ps1 not found: {0}" -f $PackageScript)
    }
    Write-Host 'Running:    tools/package_addon.ps1'
    & $PackageScript
    $code = $LASTEXITCODE
    if ($code -ne 0) { Stop-Script 6 ("package_addon.ps1 failed with exit code {0}" -f $code) }
    $text = [IO.File]::ReadAllText($AddonCfg)
    $m = [regex]::Match($text, '(?m)^\s*version\s*=\s*"([0-9A-Za-z.\-+]+)"')
    if (-not $m.Success) { Stop-Script 1 ("No version in {0}" -f $AddonCfg) }
    $zip = Join-Path $RepoRoot ("build\ps1_resurrect-{0}.zip" -f $m.Groups[1].Value)
    if (-not (Test-Path -LiteralPath $zip -PathType Leaf)) { Stop-Script 1 ("Zip not found: {0}" -f $zip) }
    return $zip
}


function New-SmokeProject {
    param([string]$Dir, [string]$ZipPath)
    New-Item -ItemType Directory -Path $Dir | Out-Null
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [IO.File]::WriteAllText((Join-Path $Dir 'project.godot'), $ProjectText.Replace("`r`n", "`n") + "`n", $utf8)
    [IO.File]::WriteAllText((Join-Path $Dir 'smoke_scene.tscn'), $SceneText.Replace("`r`n", "`n") + "`n", $utf8)
    Copy-Item -LiteralPath $CheckScript -Destination (Join-Path $Dir 'smoke_check.gd')
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::ExtractToDirectory($ZipPath, $Dir)
    if (-not (Test-Path -LiteralPath (Join-Path $Dir 'addons\ps1_resurrect\plugin.cfg') -PathType Leaf)) {
        Stop-Script 1 'Zip did not unpack to addons/ps1_resurrect/ in the temp project.'
    }
}


function Invoke-Import {
    param([string]$GodotPath, [string]$Dir)
    foreach ($pass in 1, 2) {
        $label = "godot --import (pass $pass)"
        Write-Host ("Running:    {0}" -f $label)
        $r = Invoke-GodotRaw -GodotPath $GodotPath -GodotArgs @('--headless', '--path', $Dir, '--import')
        $hits = @(Get-ScanHits -Text $r.Text -Patterns @('SCRIPT ERROR', 'Parse Error'))
        if ($r.Code -ne 0 -or $hits.Count -gt 0) {
            Show-Tail $r.Text
            Stop-Script 3 ("{0} failed (exit {1}, {2} error line(s))" -f $label, $r.Code, $hits.Count)
        }
    }
}


function Invoke-Mode {
    param([string]$GodotPath, [string]$Dir, [string]$Mode, [string]$Marker)
    $label = "smoke_check.gd $Mode"
    Write-Host ("Running:    {0}" -f $label)
    $r = Invoke-GodotRaw -GodotPath $GodotPath -GodotArgs @(
        '--headless', '--path', $Dir, '--script', 'res://smoke_check.gd', '--', $Mode)
    $hits = @(Get-ScanHits -Text $r.Text -Patterns @('SCRIPT ERROR', 'Parse Error', 'SMOKE_FAIL'))
    $found = @($r.Text | Where-Object { $_.Contains($Marker) })
    if ($r.Code -ne 0 -or $hits.Count -gt 0 -or $found.Count -eq 0) {
        Show-Tail $r.Text
        Stop-Script 4 ("{0} failed (exit {1}, marker '{2}' {3}, {4} error line(s))" -f `
            $label, $r.Code, $Marker, $(if ($found.Count -gt 0) { 'found' } else { 'missing' }), $hits.Count)
    }
    Write-Host ("Result:     {0}" -f ($found | Select-Object -First 1))
}


function Invoke-WindowedPass {
    param([string]$GodotPath, [string]$Dir)
    Write-Host ("Running:    windowed pass, OpenGL 3, {0} frames" -f $WindowedFrames)
    $r = Invoke-GodotRaw -GodotPath $GodotPath -GodotArgs @(
        '--path', $Dir, '--rendering-driver', 'opengl3', '--resolution', '640x480',
        '--quit-after', [string]$WindowedFrames)
    $hits = @(Get-ScanHits -Text $r.Text -Patterns $ScanPatterns)
    if ($r.Code -ne 0 -or $hits.Count -gt 0) {
        Show-Tail $r.Text
        $hits | Select-Object -First 20 | ForEach-Object { [Console]::Error.WriteLine($_) }
        Stop-Script 5 ("Windowed pass failed (exit {0}, {1} error line(s))" -f $r.Code, $hits.Count)
    }
    Write-Host 'Windowed:   ok, no shader or script error text'
}


function Remove-SmokeDir {
    param([string]$Dir, [string]$TempRoot)
    if (-not (Test-Path -LiteralPath $Dir)) { return }
    $full = [IO.Path]::GetFullPath($Dir).TrimEnd('\', '/')
    $root = [IO.Path]::GetFullPath($TempRoot).TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
    $leaf = Split-Path -Leaf $full
    $ok = $full.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) -and $leaf.StartsWith('ps1_addon_smoke_')
    if (-not $ok) {
        [Console]::Error.WriteLine(("Temp-path guard refused to delete: {0}" -f $full))
        $script:GuardFailed = $true
        return
    }
    Remove-Item -LiteralPath $full -Recurse -Force -ErrorAction SilentlyContinue
}


function Remove-UserData {
    # The windowed run creates %APPDATA%\Godot\app_userdata\<project name>. Remove it only when this run made it.
    param([bool]$ExistedBefore)
    if ($ExistedBefore -or -not $env:APPDATA) { return }
    $path = Join-Path $env:APPDATA ('Godot\app_userdata\' + $ProjectName)
    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction SilentlyContinue }
}


function Main {
    Write-Host ("PowerShell: {0}" -f $PSVersionTable.PSVersion)
    if (-not (Test-Path -LiteralPath $CheckScript -PathType Leaf)) {
        Stop-Script 1 ("smoke_check.gd not found: {0}" -f $CheckScript)
    }
    $godotPath = Resolve-Godot -Path $Godot
    $zip = Invoke-Package
    Write-Host ("Zip:        {0}" -f $zip)

    $tempRoot = [IO.Path]::GetTempPath()
    $dir = Join-Path $tempRoot ('ps1_addon_smoke_' + [Guid]::NewGuid().ToString('N'))
    $userData = if ($env:APPDATA) { Join-Path $env:APPDATA ('Godot\app_userdata\' + $ProjectName) } else { '' }
    $userDataExisted = [bool]($userData -and (Test-Path -LiteralPath $userData))
    $script:GuardFailed = $false
    Write-Host ("Temp:       {0}" -f $dir)
    try {
        New-SmokeProject -Dir $dir -ZipPath $zip
        Invoke-Import -GodotPath $godotPath -Dir $dir
        Invoke-Mode -GodotPath $godotPath -Dir $dir -Mode 'register' -Marker ("REGISTERED {0}" -f $ExpectedGlobals)
        Invoke-Mode -GodotPath $godotPath -Dir $dir -Mode 'verify' -Marker 'SMOKE_OK'
        if ($Windowed) { Invoke-WindowedPass -GodotPath $godotPath -Dir $dir }
    } finally {
        Remove-SmokeDir -Dir $dir -TempRoot $tempRoot
        if ($Windowed) { Remove-UserData -ExistedBefore $userDataExisted }
    }
    if ($script:GuardFailed) { Stop-Script 9 'Temp folder was not deleted (guard).' }

    Write-Host ''
    if (-not $Windowed) {
        Write-Host 'Windowed pass not run. A headless pass uses the dummy renderer and cannot compile shaders:'
        Write-Host 'shader compilation is NOT VERIFIED by this run. Use -Windowed in a GPU session.'
    } else {
        Write-Host 'Windowed pass ran with the OpenGL 3 driver (shader compile checked on this machine only).'
    }
    Stop-Script 0 'Addon smoke ok (SMOKE_OK).'
}

Main
