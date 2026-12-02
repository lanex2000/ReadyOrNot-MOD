# tools 目录约定

外部工具一律放这里，按名一目录，不放仓根、不放 work\。

| 目录 | 内容 | 用法 |
| --- | --- | --- |
| repak\ | repak.exe 与 oo2core_9_win64.dll | 列包/解包/打包，v11 与 Oodle 都支持 |
| uassetapi\cli\ | 自建 UAssetAPI 命令行（.NET 10） | 见下方命令 |
| fmodel\ | FModel（CUE4Parse 前端） | 图形界面浏览 pak |
| hexeditor\ | ImHex 便携版 | 人工核对字节与偏移 |
| sysinternals\ | strings.exe / strings64.exe | 二进制扒字符串 |
| ue4ss\ | UE4SS v3.0.1 解包留档 | 拷进 Binaries\Win64 才生效 |

## UAssetAPI 命令行

首次构建

    cd tools\uassetapi\cli
    dotnet build -c Release

导出与回写（资产与同名 .uexp 要放一起）

    dotnet bin\Release\net10.0\UAssetCli.dll tojson <a.uasset> [a.json]
    dotnet bin\Release\net10.0\UAssetCli.dll fromjson <a.json> <out.uasset>

判据：BasePlayer 与 AmmoDataTable 往返后与原件逐字节一致（2026-12-02 实测）。

## 打包命令

    tools\repak.exe pack <目录> out\pakchunkNN-名字_P.pak --version V11 --compression Oodle

不写 --compression 会打成未压缩包，和官方包不一致。
