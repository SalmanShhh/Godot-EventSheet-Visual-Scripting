# Photographs the Inspector looks in a REAL editor without touching the developer's own settings.
#
# The editor reads and writes its settings under %APPDATA%\Godot. This wrapper points APPDATA at a
# separate folder for the child process only (-Script names another harness to run in that same sandbox), seeds that folder with the theme and scale of the
# variant asked for, and runs tools/render_inspector_looks.gd, which refuses to run unless the
# editor reports its config folder under that path.
#
#   $env:GODOT = "<path to the _console binary>"
#   powershell -File tools/render_inspector_looks.ps1 -Variant dark|light|scaled -Out <folder> [-Only a,b]
param(
	[ValidateSet("dark", "light", "scaled")][string]$Variant = "dark",
	[Parameter(Mandatory = $true)][string]$Out,
	[string]$Only = "",
	[int]$Width = 0,
	[string]$Script = "tools/render_inspector_looks.gd",
	[string]$Sandbox = (Join-Path ([System.IO.Path]::GetTempPath()) "eventforge_look_photos")
)

$ErrorActionPreference = "Stop"
if (-not $env:GODOT) { throw "Set `$env:GODOT to the Godot console binary first." }
$config = Join-Path $Sandbox $Variant
New-Item -ItemType Directory -Force -Path (Join-Path $config "Godot") | Out-Null
$lines = @('[gd_resource type="EditorSettings" format=3]', '', '[resource]')
if ($Variant -eq "light") { $lines += 'interface/theme/color_preset = "Light"' }
if ($Variant -eq "scaled") {
	$lines += 'interface/editor/appearance/display_scale = 7'
	$lines += 'interface/editor/appearance/custom_display_scale = 1.5'
}
# The editor reads the file named for its own version and saves one if there is none, so earlier ones go
# and the seed is written under the version of the Godot that is about to run.
$version = [regex]::Match((& $env:GODOT --version | Out-String), "(\d+)\.(\d+)")
if (-not $version.Success) { throw "Could not read the version of $env:GODOT." }
Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $config "Godot\editor_settings-*.tres")
Set-Content -Path (Join-Path $config ("Godot\editor_settings-{0}.tres" -f $version.Value)) -Value $lines -Encoding utf8

# The editor keeps the dock layout, and so the Inspector width, in the project cache; a run at the
# default width starts with none saved, so an earlier narrow or wide run cannot leak into it.
if ($Width -le 0) { Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path (Get-Location) ".godot/editor/editor_layout.cfg") }

$realAppData = $env:APPDATA
$env:APPDATA = $config
try {
	$extra = @("out=$Out", "tag=$Variant", "config=$config")
	if ($env:LOOK_DEBUG) { $extra += "debug=1" }
	if ($Only) { $extra += "only=$Only" }
	if ($Width -gt 0) { $extra += "width=$Width" }
	& $env:GODOT --editor --path . --script $Script -- @extra
}
finally {
	$env:APPDATA = $realAppData
}
