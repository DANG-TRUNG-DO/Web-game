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

New-Item -ItemType Directory -Force -Path $outDir | Out-Null
Write-Host "Exporting Card War HTML5 (Single-Threaded) -> $outHtml ..."
& $godot --headless --path $projectDir --export-release "Web" $outHtml
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}
Write-Host "Export thành công! Mở http://localhost:3098 (Mock Platform) hoặc http://localhost:3001."
