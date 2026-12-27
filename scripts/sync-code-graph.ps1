<#
.SYNOPSIS
    Scans the Arcadia monorepo to generate or verify an up-to-date inventory
    of modules, cross-module edges, Flyway migrations, and Godot scripts,
    preventing docs/CODE_GRAPH.md from drifting out of date.

.PARAMETER Update
    Updates the auto-generated inventory section at the bottom of docs/CODE_GRAPH.md.

.PARAMETER Check
    Exits with code 1 if docs/CODE_GRAPH.md's auto-generated inventory is out of sync.
#>
param(
    [switch]$Update,
    [switch]$Check
)

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$GraphFile = Join-Path $RepoRoot "docs\CODE_GRAPH.md"

function Get-RelativePaths($BasePath, $IncludePatterns = $null) {
    $full = Join-Path $RepoRoot $BasePath
    if (-not (Test-Path $full)) { return @() }
    $params = @{ Path = $full; Recurse = $true; File = $true }
    if ($IncludePatterns) { $params.Include = $IncludePatterns }
    Get-ChildItem @params |
        Where-Object { $_.FullName -notmatch '\\\.godot\\' } |
        ForEach-Object { $_.FullName.Substring($RepoRoot.Length + 1).Replace('\', '/') } |
        Sort-Object
}

function Get-LatestMigration($RelDir) {
    $full = Join-Path $RepoRoot $RelDir
    if (-not (Test-Path $full)) { return "none" }
    $files = Get-ChildItem -Path $full -Filter "V*.sql" -File
    if (-not $files) { return "none" }
    $latest = $files | Sort-Object { [int]($_.Name -replace '^V(\d+)__.*','$1') } | Select-Object -Last 1
    return "$($latest.Name) (total: $($files.Count))"
}

function Get-PlatformCrossModuleEdges {
    $base = Join-Path $RepoRoot "webplatform\backend\src\main\java\com\arcadia\platform\modules"
    if (-not (Test-Path $base)) { return @() }
    $edges = New-Object System.Collections.Generic.HashSet[string]
    Get-ChildItem -Path $base -Recurse -Filter "*.java" | ForEach-Object {
        $rel = $_.FullName.Substring($base.Length + 1)
        $srcMod = ($rel -split '\\')[0]
        $matches = Select-String -Path $_.FullName -Pattern 'import\s+com\.arcadia\.platform\.modules\.([a-z]+)\.'
        foreach ($m in $matches) {
            $dstMod = $m.Matches[0].Groups[1].Value
            if ($srcMod -ne $dstMod) {
                [void]$edges.Add("$srcMod -> $dstMod")
            }
        }
    }
    return ($edges | Sort-Object)
}

$platJava = Get-RelativePaths "webplatform/backend/src/main/java" @("*.java")
$platFe = Get-RelativePaths "webplatform/frontend/src" @("*.ts", "*.tsx")
$cwJava = Get-RelativePaths "games/card-war/backend/src/main/java" @("*.java")
$cwGd = Get-RelativePaths "games/card-war/client" @("*.gd")
$cwTscn = Get-RelativePaths "games/card-war/client" @("*.tscn")
$contracts = Get-RelativePaths "contracts"
$adrs = Get-RelativePaths "docs/adr" @("*.md")
$skills = Get-RelativePaths ".agents/skills" @("SKILL.md")

$platMig = Get-LatestMigration "webplatform/backend/src/main/resources/db/migration"
$cwMig = Get-LatestMigration "games/card-war/backend/src/main/resources/db/migration"
$crossEdges = Get-PlatformCrossModuleEdges

$sb = [System.Text.StringBuilder]::new()
[void]$sb.AppendLine("<!-- AUTO-GENERATED-INVENTORY:START -->")
[void]$sb.AppendLine("## 7. Auto-Synced Codebase Snapshot")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("> Được sinh tự động bởi ``scripts/sync-code-graph.ps1 -Update``. Chạy ``scripts/sync-code-graph.ps1 -Check`` để phát hiện drift.")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("| Metric | Value |")
[void]$sb.AppendLine("| :--- | :--- |")
[void]$sb.AppendLine("| Platform Backend Java files | $($platJava.Count) |")
[void]$sb.AppendLine("| Platform Frontend TS/TSX files | $($platFe.Count) |")
[void]$sb.AppendLine("| Card War Backend Java files | $($cwJava.Count) |")
[void]$sb.AppendLine("| Card War Godot Scripts / Scenes | $($cwGd.Count) scripts / $($cwTscn.Count) scenes |")
[void]$sb.AppendLine("| Platform Flyway Latest | ``$platMig`` |")
[void]$sb.AppendLine("| Card War Flyway Latest | ``$cwMig`` |")
[void]$sb.AppendLine("| Contracts / ADRs / Project Skills | $($contracts.Count) contracts / $($adrs.Count) ADRs / $($skills.Count) skills |")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("**Verified Platform Cross-Module Edges:**")
foreach ($e in $crossEdges) {
    [void]$sb.AppendLine("- ``$e``")
}
[void]$sb.AppendLine("<!-- AUTO-GENERATED-INVENTORY:END -->")

$generatedBlock = $sb.ToString().TrimEnd()

if (-not $Update -and -not $Check) {
    Write-Output $generatedBlock
    exit 0
}

$content = Get-Content -Path $GraphFile -Raw -Encoding UTF8
$pattern = '(?s)<!-- AUTO-GENERATED-INVENTORY:START -->.*<!-- AUTO-GENERATED-INVENTORY:END -->'

if ($content -match $pattern) {
    $newContent = [regex]::Replace($content, $pattern, $generatedBlock)
} else {
    $newContent = $content.TrimEnd() + "`r`n`r`n---`r`n`r`n" + $generatedBlock + "`r`n"
}

if ($Check) {
    $normOld = $content.Replace("`r`n", "`n").TrimEnd()
    $normNew = $newContent.Replace("`r`n", "`n").TrimEnd()
    if ($normOld -ne $normNew) {
        Write-Error "docs/CODE_GRAPH.md is out of sync with the codebase. Run: .\scripts\sync-code-graph.ps1 -Update"
        exit 1
    }
    Write-Host "OK: docs/CODE_GRAPH.md is in sync with the codebase."
    exit 0
}

if ($Update) {
    Set-Content -Path $GraphFile -Value $newContent -Encoding UTF8 -NoNewline
    Write-Host "Updated docs/CODE_GRAPH.md with latest codebase snapshot."
}
