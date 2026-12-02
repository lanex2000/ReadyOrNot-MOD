# tools 目录约定

外部工具一律放这里，按名一目录，不放仓根、不放 work\。

| 目录 | 内容 | 状态 |
| --- | --- | --- |
| repak\ | repak.exe 与 oo2core_9_win64.dll | 可用 |
| uassetapi\cli\ | 自建 UAssetAPI 命令行（.NET 10） | 可用，已验往返一致 |
| sysinternals\ | strings.exe / strings64.exe | 可用，首次跑须带 -accepteula |
| hexeditor\ | Frhed 十六进制编辑器 | 可用，GUI 未验 |
| fmodel\ | FModel 4.4.4 单文件版 | 可用，已验能起来 |
| ue4ss\ | UE4SS v3.0.1 解包留档 | 拷进 Binaries\Win64 才生效 |

## UAssetAPI 命令行

首次构建

    cd tools\uassetapi\cli
    dotnet build -c Release

导出与回写（资产与同名 .uexp 要放一起）

    dotnet bin\Release\net10.0\UAssetCli.dll tojson <a.uasset> [a.json]
    dotnet bin\Release\net10.0\UAssetCli.dll fromjson <a.json> <out.uasset>

判据：BasePlayer 与 AmmoDataTable 往返后与原件逐字节一致（2026-12-02 实测）。

## strings

    tools\sysinternals\strings.exe -n 6 <文件>

首次运行先跑一次带 -accepteula，否则只打 EULA 然后退出。

## 打包

    tools\repak.exe pack <目录> out\pakchunkNN-名字_P.pak --version V11 --compression Oodle

不写 --compression 会打成未压缩包，和官方包不一致。
## FModel

    tools\fmodel\FModel.exe

单文件自包含版，首次在受限环境启动若报「Failed to determine location for extracting embedded files」，
先设环境变量再启动

    set DOTNET_BUNDLE_EXTRACT_BASE_DIR=<绝对路径>\tools\fmodel\.cache
