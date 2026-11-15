param(
    [string]$Godot = "C:\Users\zhuyq\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe",
    [string]$Preset = "Windows Desktop"
)

$ErrorActionPreference = "Stop"
$project = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$build = Join-Path $project "build"
$out = Join-Path $build "GeometryWar.exe"

if (-not (Test-Path $Godot)) { throw "Godot not found: $Godot" }
New-Item -ItemType Directory -Force -Path $build | Out-Null

Write-Host "Importing resources..."
& $Godot --headless --path $project --import | Out-Host
if ($LASTEXITCODE -ne 0) { throw "Godot import failed ($LASTEXITCODE)" }

Write-Host "Exporting release..."
& $Godot --headless --path $project --export-release $Preset $out | Out-Host
if ($LASTEXITCODE -ne 0) { throw "Godot export failed ($LASTEXITCODE)" }
if (-not (Test-Path $out)) { throw "Export produced no exe at $out" }

# Refresh the desktop shortcut on every build so it always points at the
# current exe. WScript.Shell is the only shortcut API available without
# extra tooling.
$desktop = [Environment]::GetFolderPath("Desktop")
$lnk = Join-Path $desktop "Geometry War.lnk"
$ws = New-Object -ComObject WScript.Shell
$sc = $ws.CreateShortcut($lnk)
$sc.TargetPath = $out
$sc.WorkingDirectory = $build
$sc.IconLocation = "$out,0"
$sc.Description = "Geometry War"
$sc.Save()

Write-Host "EXPORTED $out"
Write-Host "SHORTCUT $lnk"
