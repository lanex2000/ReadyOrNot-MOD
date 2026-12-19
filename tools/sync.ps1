<#
.SYNOPSIS
    严阵以待(Ready or Not) MOD 一键打包与同步脚本
.EXAMPLE
    .\tools\sync.ps1                       # 默认打包并同步 clean + lua
    .\tools\sync.ps1 -Target all           # 重打全部并同步 clean/ammo/zh/lua
    .\tools\sync.ps1 -Target full          # 重打 full 并切换游戏为 full 版
    .\tools\sync.ps1 -Target zh            # 自动重编 Game.locres 后打包同步
    .\tools\sync.ps1 -Target lua           # 同步整个 Scripts\ 目录到游戏
    .\tools\sync.ps1 -Target full -PackOnly
#>
param(
    [string[]]$Target = @("clean", "lua"),
    [switch]$PackOnly,
    [string]$GameDir = $(if ($env:RON_GAME_DIR) { $env:RON_GAME_DIR } else { "E:\SteamLibrary\steamapps\common\Ready Or Not\ReadyOrNot" })
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName Microsoft.VisualBasic
$repo = Split-Path -Parent $PSScriptRoot
$repak = Join-Path $repo "tools\repak.exe"
$outDir = Join-Path $repo "out"
$gameModsDir = Join-Path $GameDir "Content\Paks\mods"
$gamePaksDir = Join-Path $GameDir "Content\Paks"
$gameLuaDir = Join-Path $GameDir "Binaries\Win64\ue4ss\Mods\RoNCombatTweaks\Scripts"
$allowedTargets = @("clean", "full", "ammo", "zh", "lua")

if (-not $PackOnly -and -not (Test-Path -LiteralPath $GameDir)) { throw "游戏目录不存在，请检查 -GameDir 或 RON_GAME_DIR: $GameDir" }
if (-not (Test-Path -LiteralPath $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }

$items = @()
foreach ($t in $Target) {
    foreach ($part in ($t -split ',')) {
        $p = $part.Trim().ToLowerInvariant()
        if (-not $p) { continue }
        if ($p -eq "all") { $items += $allowedTargets }
        elseif ($allowedTargets -contains $p) { $items += $p }
        else { throw "未知 -Target: $p（允许: $($allowedTargets -join ', '), all）" }
    }
}
$items = @($items | Select-Object -Unique)
if ($items.Count -eq 0) { throw "未指定有效 -Target" }

function Remove-FileRecycle {
    param([string]$Path)
    if (Test-Path -LiteralPath $Path) { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($Path, 'OnlyErrorDialogs', 'SendToRecycleBin') }
}
function Remove-DirRecycle {
    param([string]$Path)
    if (Test-Path -LiteralPath $Path) { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($Path, 'OnlyErrorDialogs', 'SendToRecycleBin') }
}
function Test-SameFileBytes {
    param([string]$A, [string]$B)
    if (-not (Test-Path -LiteralPath $A) -or -not (Test-Path -LiteralPath $B)) { return $false }
    $fa = Get-Item -LiteralPath $A; $fb = Get-Item -LiteralPath $B
    if ($fa.Length -ne $fb.Length) { return $false }
    $ba = [IO.File]::ReadAllBytes($A); $bb = [IO.File]::ReadAllBytes($B)
    for ($i = 0; $i -lt $ba.Length; $i++) { if ($ba[$i] -ne $bb[$i]) { return $false } }
    return $true
}

function Invoke-Pack {
    param([string]$SrcDir, [string]$PakName, [string[]]$SubDirs)
    if (-not (Test-Path -LiteralPath $repak)) { throw "找不到 repak.exe: $repak" }
    $stage = Join-Path $env:TEMP ("ron_stage_" + [guid]::NewGuid().ToString("N").Substring(0, 8))
    $tmpPak = Join-Path $outDir ($PakName + ".tmp")
    try {
        if (-not (Test-Path -LiteralPath $SrcDir)) { throw "源目录不存在: $SrcDir" }
        if (-not $SubDirs -or $SubDirs.Count -eq 0) { throw "必须显式指定 -SubDirs" }
        $inner = Join-Path $stage "ReadyOrNot"
        New-Item -ItemType Directory -Path $inner -Force | Out-Null
        $copied = 0
        foreach ($sd in $SubDirs) {
            $sp = Join-Path $SrcDir $sd
            if (Test-Path -LiteralPath $sp) { Copy-Item -LiteralPath $sp -Destination (Join-Path $inner $sd) -Recurse -Force; $copied++ }
        }
        if ($copied -eq 0) { throw "源目录无有效子目录: $SrcDir ($($SubDirs -join ','))" }
        Remove-FileRecycle $tmpPak
        & $repak pack $stage $tmpPak --version V11 --compression Oodle | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "repak pack 失败: $PakName exit=$LASTEXITCODE" }
        if (-not (Test-Path -LiteralPath $tmpPak)) { throw "repak pack 未产出临时包: $tmpPak" }
        $list = @(& $repak list $tmpPak)
        if ($LASTEXITCODE -ne 0) { throw "repak list 失败: $PakName exit=$LASTEXITCODE" }
        $cnt = $list.Count
        if ($cnt -le 0) { throw "空包，拒绝覆盖: $PakName" }
        $outPak = Join-Path $outDir $PakName
        Move-Item -LiteralPath $tmpPak -Destination $outPak -Force
        $kb = [math]::Round((Get-Item -LiteralPath $outPak).Length / 1KB, 1)
        Write-Host ("[PACK] {0}: {1} files, {2}KB" -f $PakName, $cnt, $kb)
        return $outPak
    } finally {
        try { Remove-DirRecycle $stage } catch { Write-Warning ("清理临时目录失败: {0}" -f $_.Exception.Message) }
        try { Remove-FileRecycle $tmpPak } catch { Write-Warning ("清理临时包失败: {0}" -f $_.Exception.Message) }
    }
}

function Sync-And-Verify {
    param([string]$Label, [string]$SrcFile, [string]$DstFile)
    if ($PackOnly) { return }
    if (-not (Test-Path -LiteralPath $SrcFile)) { throw "待同步文件不存在: $SrcFile" }
    $dstParent = Split-Path -Parent $DstFile
    if (-not (Test-Path -LiteralPath $dstParent)) { New-Item -ItemType Directory -Path $dstParent -Force | Out-Null }
    $tmp = $DstFile + ".tmp"
    try {
        Copy-Item -LiteralPath $SrcFile -Destination $tmp -Force
        if (-not (Test-SameFileBytes $SrcFile $tmp)) { throw "临时件逐字节校验失败 $Label" }
        Move-Item -LiteralPath $tmp -Destination $DstFile -Force
        if (-not (Test-SameFileBytes $SrcFile $DstFile)) { throw "落盘逐字节校验失败 $Label" }
        Write-Host ("[SYNC] {0}: OK (逐字节一致)" -f $Label)
    } finally {
        try { Remove-FileRecycle $tmp } catch { Write-Warning ("清理同步临时件失败: {0}" -f $_.Exception.Message) }
    }
}

function Remove-ConflictPak {
    param([string]$Name)
    foreach ($d in @($gameModsDir, $gamePaksDir)) {
        $p = Join-Path $d $Name
        if (Test-Path -LiteralPath $p) {
            Remove-FileRecycle $p
            Write-Host ("[CLEANUP] 移除冲突包: {0}" -f $p)
        }
    }
}

$wantClean = $items -contains "clean"
$wantFull  = $items -contains "full"

if ($wantClean) {
    $pak = Invoke-Pack -SrcDir (Join-Path $repo "mods\v1.6-clean") -PakName "pakchunk1600-Mod_RoN_Custom_Clean_P.pak" -SubDirs @("Config", "Content", "Plugins")
    if (-not $PackOnly) {
        Sync-And-Verify -Label "1600-clean" -SrcFile $pak -DstFile (Join-Path $gameModsDir "pakchunk1600-Mod_RoN_Custom_Clean_P.pak")
        Remove-ConflictPak "pakchunk1600-Mod_RoN_Custom_Full_P.pak"
    }
}

if ($wantFull) {
    $pak = Invoke-Pack -SrcDir (Join-Path $repo "mods\v1.6-full") -PakName "pakchunk1600-Mod_RoN_Custom_Full_P.pak" -SubDirs @("Config", "Content", "Plugins")
    if (-not $PackOnly -and -not $wantClean) {
        Sync-And-Verify -Label "1600-full" -SrcFile $pak -DstFile (Join-Path $gameModsDir "pakchunk1600-Mod_RoN_Custom_Full_P.pak")
        Remove-ConflictPak "pakchunk1600-Mod_RoN_Custom_Clean_P.pak"
    } elseif (-not $PackOnly) {
        Write-Host "[INFO] all 模式下 Full 版已打包至 out 备用，游戏内保持 Clean 版"
    }
}

if ($items -contains "ammo") {
    $pak = Invoke-Pack -SrcDir (Join-Path $repo "mods\ammo-expansion") -PakName "pakchunk1610-Mod_AmmoExpansion_P.pak" -SubDirs @("Content", "Plugins")
    Sync-And-Verify -Label "1610-ammo" -SrcFile $pak -DstFile (Join-Path $gameModsDir "pakchunk1610-Mod_AmmoExpansion_P.pak")
}

if ($items -contains "zh") {
    $node = Get-Command node -ErrorAction Stop
    $buildLocres = Join-Path $repo "mods\zh-fix\build-locres.mjs"
    & $node.Source $buildLocres
    if ($LASTEXITCODE -ne 0) { throw "build-locres.mjs 失败: exit=$LASTEXITCODE" }
    $pak = Invoke-Pack -SrcDir (Join-Path $repo "mods\zh-fix") -PakName "pakchunk1620-Mod_ZH_Fix_P.pak" -SubDirs @("Content")
    Sync-And-Verify -Label "1620-zh" -SrcFile $pak -DstFile (Join-Path $gameModsDir "pakchunk1620-Mod_ZH_Fix_P.pak")
}

if ($items -contains "lua") {
    $srcRoot = Join-Path $repo "mods\RoNCombatTweaks\Scripts"
    if (-not (Test-Path -LiteralPath $srcRoot)) { throw "找不到 Lua Scripts 目录: $srcRoot" }
    $srcFiles = @(Get-ChildItem -LiteralPath $srcRoot -Recurse -File -Filter "*.lua")
    if ($srcFiles.Count -eq 0) { throw "Scripts 目录无 Lua 文件" }
    if (-not $PackOnly) {
        if (-not (Test-Path -LiteralPath $gameLuaDir)) { New-Item -ItemType Directory -Path $gameLuaDir -Force | Out-Null }
        $expected = @{}
        foreach ($f in $srcFiles) {
            $rel = $f.FullName.Substring($srcRoot.Length).TrimStart('\', '/')
            $expected[$rel] = $f.FullName
            Sync-And-Verify -Label ("lua/" + $rel) -SrcFile $f.FullName -DstFile (Join-Path $gameLuaDir $rel)
        }
        $dstFiles = @(Get-ChildItem -LiteralPath $gameLuaDir -Recurse -File -Filter "*.lua")
        foreach ($df in $dstFiles) {
            $rel = $df.FullName.Substring($gameLuaDir.Length).TrimStart('\', '/')
            if (-not $expected.ContainsKey($rel)) { Remove-FileRecycle $df.FullName; Write-Host ("[CLEANUP] 移除旧 Lua: {0}" -f $rel) }
        }
        $dstCount = @(Get-ChildItem -LiteralPath $gameLuaDir -Recurse -File -Filter "*.lua").Count
        if ($dstCount -ne $srcFiles.Count) { throw "Lua 文件清单数量不一致: src=$($srcFiles.Count) dst=$dstCount" }
        foreach ($rel in $expected.Keys) {
            $dst = Join-Path $gameLuaDir $rel
            if (-not (Test-Path -LiteralPath $dst)) { throw "Lua 缺失: $rel" }
            if (-not (Test-SameFileBytes $expected[$rel] $dst)) { throw "Lua 逐字节不一致: $rel" }
        }
        Write-Host ("[SYNC] lua: OK ({0} files, 清单与逐字节一致)" -f $srcFiles.Count)
    }
}
