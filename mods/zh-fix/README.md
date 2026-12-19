# zh-fix 简中翻译修正

- 数据源：`patches.json`（38 键：首批 8 键 + A 区口径统一 + B 区确定性错翻/坏标签 + Gas→催泪瓦斯 + 2 组共享 `strIdx` 兄弟键补齐）
- 构建：`node mods/zh-fix/build-locres.mjs` 读取原版 `work/locres/zh/Game.locres`，在内存生成并回读自验后写 `Content\Localization\Game\zh\Game.locres`；原版输入由 `pakchunk0-Windows.pak` 解出.
- 打包：`.\tools\sync.ps1 -Target zh` 会自动先跑 build-locres 再打包 `out\pakchunk1620-Mod_ZH_Fix_P.pak` 并同步到游戏 `Content\Paks\mods\`（会检查退出码、临时包、子目录与文件清单）；安装前关闭游戏并清理父/子目录同名旧 1600/1620 冲突.
- 低危加固：`readFString` 检查长度头越界，对 `keyCount < 0` 显式报错；补丁目标含内嵌 NUL 直接拒绝；回读自验校验 refCount/条目/文本.
- 候选出处：`candidates.md`；当前已合入 A 区统一与 B 区确定性项目，未核的 C 区其余命令文案仍待后续逐条列键.
- 2026-12-16：新增 36 键 patches、build-locres 加固、sync.ps1 zh 联动与 pakchunk1620 说明.
