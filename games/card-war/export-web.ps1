$ErrorActionPreference = "Stop"

$godot = "C:\Users\PC\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
$projectDir = Join-Path $PSScriptRoot "client"
$outDir = Join-Path $PSScriptRoot "web-export"
$outHtml = Join-Path $outDir "index.html"

$tplDir = Join-Path $env:APPDATA "Godot\export_templates\4.8.stable"
if (-not (Test-Path $tplDir)) {
    Write-Error "Chưa tìm thấy Godot 4.8 Export Templates tại: $tplDir`nHãy mở Godot Editor -> Editor -> Manage Export Templates -> Download and Install (hoặc cài từ file .tpz)."
    exit 1
}

$presetFile = Join-Path $projectDir "export_presets.cfg"
if (-not (Test-Path $presetFile)) {
    Write-Host "Creating default Single-Threaded Web export_presets.cfg ..."
    @'
[preset.0]

name="Web"
platform="Web"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path="../web-export/index.html"
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
seed=0
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]

custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=true
html/custom_html_shell=""
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
'@ | Set-Content -Path $presetFile -Encoding UTF8
}

New-Item -ItemType Directory -Force -Path $outDir | Out-Null
Write-Host "Importing Godot resources & class_name cache ..."
& $godot --headless --path $projectDir --import --quit
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}
$packsDir = Join-Path $outDir "packs"
New-Item -ItemType Directory -Force -Path $packsDir | Out-Null
$originalPresets = [System.IO.File]::ReadAllBytes($presetFile)
try {
    & $godot --headless --path $projectDir --script res://tools/prepare_arena_exports.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    Write-Host "Exporting Card War HTML5 (Single-Threaded) -> $outHtml ..."
    & $godot --headless --path $projectDir --export-release "Web" $outHtml
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    $arenaPacks = [ordered]@{
        Arena3DCandyPack = "arena3d_candy_v1.pck"
        Arena3DGptCandyWorldPack = "arena3d_gpt_candy_world_v2.pck"
        Arena3DMeadowMillPack = "arena3d_meadow_mill_v2.pck"
        Arena3DNonSongGamVocPack = "arena3d_non_song_gam_voc_v1.pck"
        Arena3DNoelPack = "arena3d_noel_v1.pck"
        Arena3DMarioWorldPack = "arena3d_mario_world_v1.pck"
        Arena3DMoonBasePack = "arena3d_moon_base_v1.pck"
        Arena3DJurassicPack = "arena3d_jurassic_v1.pck"
    }
    foreach ($preset in $arenaPacks.Keys) {
        $pack = Join-Path $packsDir $arenaPacks[$preset]
        Write-Host "Exporting $preset -> $pack ..."
        & $godot --headless --path $projectDir --export-pack $preset $pack
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    }
} finally {
    [System.IO.File]::WriteAllBytes($presetFile, $originalPresets)
}
Write-Host "Export thành công! Mở http://localhost:3098 (Mock Platform) hoặc http://localhost:3001."
