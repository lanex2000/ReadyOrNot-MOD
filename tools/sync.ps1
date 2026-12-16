<#
.SYNOPSIS
    严阵以待(Ready or Not) MOD 一键打包与同步脚本
.EXAMPLE
    .\tools\sync.ps1                       # 默认打包并同步 clean + lua
    .\tools\sync.ps1 -Target all           # 重打 clean/full/ammo/zh 并同步 clean + ammo + zh + lua
    .\tools\sync.ps1 -Target full          # 重打 full 并切换游戏为 full 版(自动清掉 clean)
    .\tools\sync.ps1 -Target ammo,lua      # 只重打弹药扩展并同步 Lua
    .\tools\sync.ps1 -Target zh           # 只重打简中翻译修正包并同步
    .\tools\sync.ps1 -Target full -PackOnly # 只打包到 out\ 不改游戏目录
#>
param(
    [string[]]$Target = @("clean", "lua"),
    [switch]$PackOnly,
    [string]$GameDir = $(if ($env:RON_GAME_DIR) { $env:RON_GAME_DIR } else { "E:\SteamLibrary\steamapps\common\Ready Or Not\ReadyOrNot" })
)

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
$repak = Join-Path $repo "tools\repak.exe"
$outDir = Join-Path $repo "out"
$gameModsDir = Join-Path $GameDir "Content\Paks\mods"
$gameLuaPath = Join-Path $GameDir "Binaries\Win64\ue4ss\Mods\RoNCombatTweaks\Scripts\main.lua"

if (-not (Test-Path $repak)) { throw "找不到 repak.exe: $repak" }
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }

# 展开逗号分隔与 all 别名
$items = @()
foreach ($t in $Target) {
    foreach ($part in ($t -split ',')) {
        $p = $part.Trim().ToLowerInvariant()
        if ($p -eq "all") { $items += @("clean", "full", "ammo", "zh", "lua") }
        elseif ($p) { $items += $p }
    }
}
$items = $items | Select-Object -Unique

function Invoke-Pack {
    param([string]$SrcDir, [string]$PakName, [string[]]$SubDirs)
    $stage = Join-Path $env:TEMP ("ron_stage_" + [guid]::NewGuid().ToString("N").Substring(0, 8))
    try {
        $inner = Join-Path $stage "ReadyOrNot"
        New-Item -ItemType Directory -Path $inner -Force | Out-Null
        if ($SubDirs -and $SubDirs.Count -gt 0) {
            foreach ($sd in $SubDirs) {
                $sp = Join-Path $SrcDir $sd
                if (Test-Path $sp) { Copy-Item $sp (Join-Path $inner $sd) -Recurse -Force }
            }
        } else {
            Copy-Item (Join-Path $SrcDir "*") $inner -Recurse -Force
        }
        $outPak = Join-Path $outDir $PakName
        & $repak pack $stage $outPak --version V11 --compression Oodle | Out-Null
        $cnt = (& $repak list $outPak).Count
        $kb = [math]::Round((Get-Item $outPak).Length / 1KB, 1)
        $hash = (Get-FileHash $outPak -Algorithm SHA256).Hash.Substring(0, 12)
        Write-Host ("[PACK] {0}: {1} files, {2}KB, sha256={3}" -f $PakName, $cnt, $kb, $hash)
        return $outPak
    } finally {
        if (Test-Path $stage) { Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

function Sync-And-Verify {
    param([string]$Label, [string]$SrcFile, [string]$DstFile)
    if ($PackOnly) { return }
    $dstParent = Split-Path -Parent $DstFile
    if (-not (Test-Path $dstParent)) { New-Item -ItemType Directory -Path $dstParent -Force | Out-Null }
    Copy-Item $SrcFile $DstFile -Force
    $h1 = (Get-FileHash $SrcFile -Algorithm SHA256).Hash.Substring(0, 12)
    $h2 = (Get-FileHash $DstFile -Algorithm SHA256).Hash.Substring(0, 12)
    if ($h1 -ne $h2) { throw "校验失败 $Label : repo=$h1 game=$h2" }
    Write-Host ("[SYNC] {0}: OK ({1})" -f $Label, $h1)
}

$wantClean = $items -contains "clean"
$wantFull  = $items -contains "full"

if ($wantClean) {
    $pak = Invoke-Pack -SrcDir (Join-Path $repo "mods\v1.6-clean") -PakName "pakchunk1600-Mod_RoN_Custom_Clean_P.pak"
    if (-not $PackOnly) {
        $other = Join-Path $gameModsDir "pakchunk1600-Mod_RoN_Custom_Full_P.pak"
        if (Test-Path $other) { Remove-Item $other -Force; Write-Host "[CLEANUP] 移除冲突的 Full 版包" }
        Sync-And-Verify -Label "1600-clean" -SrcFile $pak -DstFile (Join-Path $gameModsDir "pakchunk1600-Mod_RoN_Custom_Clean_P.pak")
    }
}

if ($wantFull) {
    $pak = Invoke-Pack -SrcDir (Join-Path $repo "mods\v1.6-full") -PakName "pakchunk1600-Mod_RoN_Custom_Full_P.pak"
    # 同时指定 clean 与 full (例如 -Target all) 时，full 仅落盘 out\ 备用，不顶掉刚装的 clean
    if (-not $PackOnly -and -not $wantClean) {
        $other = Join-Path $gameModsDir "pakchunk1600-Mod_RoN_Custom_Clean_P.pak"
        if (Test-Path $other) { Remove-Item $other -Force; Write-Host "[CLEANUP] 移除冲突的 Clean 版包" }
        Sync-And-Verify -Label "1600-full" -SrcFile $pak -DstFile (Join-Path $gameModsDir "pakchunk1600-Mod_RoN_Custom_Full_P.pak")
    } elseif (-not $PackOnly) {
        Write-Host "[INFO] all 模式下 Full 版已打包至 out\ 备用，游戏内保持 Clean 版"
    }
}

if ($items -contains "ammo") {
    $pak = Invoke-Pack -SrcDir (Join-Path $repo "mods\ammo-expansion") -PakName "pakchunk1610-Mod_AmmoExpansion_P.pak" -SubDirs @("Content", "Plugins")
    Sync-And-Verify -Label "1610-ammo" -SrcFile $pak -DstFile (Join-Path $gameModsDir "pakchunk1610-Mod_AmmoExpansion_P.pak")
}

if ($items -contains "zh") {
    $pak = Invoke-Pack -SrcDir (Join-Path $repo "mods\zh-fix") -PakName "pakchunk1620-Mod_ZH_Fix_P.pak" -SubDirs @("Content")
    Sync-And-Verify -Label "1620-zh" -SrcFile $pak -DstFile (Join-Path $gameModsDir "pakchunk1620-Mod_ZH_Fix_P.pak")
}

if ($items -contains "lua") {
    $srcLua = Join-Path $repo "mods\RoNCombatTweaks\main.lua"
    Sync-And-Verify -Label "main.lua" -SrcFile $srcLua -DstFile $gameLuaPath
}
