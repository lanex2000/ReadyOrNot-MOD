# tools 目录约定

外部工具一律放这里，按名一目录，不放仓根、不放 work\。

| 目录 | 内容 | 状态 |
| --- | --- | --- |
| repak\ | repak.exe 与 oo2core_9_win64.dll | 可用 |
| uassetapi\cli\ | 自建 UAssetAPI 命令行（.NET 10） | 可用：usmap 查询、tojson/fromjson、数值/文本/FName 修改 |
| sysinternals\ | strings.exe / strings64.exe | 可用，首次跑须带 -accepteula |
| hexeditor\ | Frhed 十六进制编辑器 | 可用，GUI 未验 |
| fmodel\ | FModel 4.4.4 单文件版 | 可用，已验能起来 |
| ue4ss\ | UE4SS v3.0.1 解包留档 | 拷进 Binaries\Win64 才生效 |

## UAssetAPI 命令行

首次构建

    cd tools\uassetapi\cli
    dotnet build -c Release

导出与改值（资产与同名 .uexp 要放一起）

    dotnet bin\Release\net10.0\UAssetCli.dll tojson <a.uasset> [a.json] [usmap]
    dotnet bin\Release\net10.0\UAssetCli.dll setfloat <a.uasset> <属性名> <值> <out.uasset> [usmap]
    dotnet bin\Release\net10.0\UAssetCli.dll settabledata <表.uasset> <字段> <值> <out.uasset> [usmap]   # 整表同值
    dotnet bin\Release\net10.0\UAssetCli.dll setcell <表.uasset> <行名> <字段> <值> <out.uasset> [usmap]
    dotnet bin\Release\net10.0\UAssetCli.dll delrows <表.uasset> <行名前缀> <out.uasset> [usmap]
    dotnet bin\Release\net10.0\UAssetCli.dll listrows <表.uasset> [usmap]   # 打印 行名 -> Archetype
    dotnet bin\Release\net10.0\UAssetCli.dll addrows <表.uasset> <规格.json> <out.uasset> [usmap]   # 按规格克隆行并改值
    dotnet bin\Release\net10.0\UAssetCli.dll addname <资产.uasset> <CDO导出名> <数组属性> <值1[,值2]> <out.uasset> [usmap]   # 向数组属性追加名字
    dotnet bin\Release\net10.0\UAssetCli.dll mulprops <资产.uasset> <CDO导出名> <系数.json> <out.uasset> [usmap]   # 按字段名乘系数
    dotnet bin\Release\net10.0\UAssetCli.dll setrowtext <表.uasset> <行名> <字段> <值> <out.uasset> [usmap] [civ]   # 改文本单元格
    dotnet bin\Release\net10.0\UAssetCli.dll setrowfields <表.uasset> <规格.json> <out.uasset> [usmap]   # 一次改多行多字段
    dotnet bin\Release\net10.0\UAssetCli.dll setstructtext <资产.uasset> <CDO导出名> <结构属性> <子字段> <值> <out.uasset> [usmap]
    dotnet bin\Release\net10.0\UAssetCli.dll setnamearray <资产.uasset> <CDO导出名> <数组属性> <值1[,值2]> <out.uasset> [usmap]
    dotnet bin\Release\net10.0\UAssetCli.dll addstrtable <本地化.uasset> <键值.json> <out.uasset> [usmap]   # 往 StringTable 加键
    dotnet bin\Release\net10.0\UAssetCli.dll fromjson <a.json> <out.uasset> [usmap]   # 必须带usmap恢复Mappings
    dotnet bin\Release\net10.0\UAssetCli.dll usmapquery <Mappings.usmap> <类名子串>
    dotnet bin\Release\net10.0\UAssetCli.dll usmapprops <Mappings.usmap> <属性子串>

判据:数值/文本修改统一做 IsFinite 与 Unversioned 浮点0拦截;写后重读自验 Export/Import 数量;FString 按 ASCII/UTF-16LE 编码;FText 修改归位 HistoryType 并清 TableId/Namespace;fromjson 带 usmap 后已可用(scratch副本验证);写盘测试只在 scratch 副本进行.
2026-12-16:新增 setstructtext/setnamearray/usmapquery/usmapprops 与精确 Export 匹配、FName.DefineDummy、容器深拷贝;setrowtext/setrowfields 的 FText 会归位 Base 或 None.
addrows 规格为 `[{"name":"新行名","base":"基准行","set":{"字段":"值"}}]`;bool 写 true/false,整型与 byte 写整数,浮点写小数
2026-12-13 在 AmmoDataTable 实测:41 行 → 58 行,原行值不变,新行 119 处字段全部落值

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
