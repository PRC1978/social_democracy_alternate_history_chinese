# 社会民主主义：架空历史 · Steam 简体中文补丁

适用于 Windows Steam 版《Social Democracy: An Alternate History》**1.5.0**，Steam Build ID **25972762**。包括中文界面、剧情、卡牌和事件文本。部分新版文本由离线机器翻译补齐，后期事件和结局尚未逐条校对。

## 安装

1. 关闭游戏，下载并解压 [最新版补丁](https://github.com/PRC1978/social_democracy_alternate_history_chinese/releases/tag/steam-1.5.0-zh-v1.0.0)。
2. 安装 Python 3.11 或更新版本，在补丁目录打开 PowerShell，执行：

   ```powershell
   py -3 patch.py
   ```

3. 从 Steam 启动游戏。首次启动默认使用中文。也可在游戏内打开「设置 → 语言 → 简体中文」。切换语言会重新开始当前游戏，请先保存。

如果没有自动找到 Steam 游戏，在 Steam 库中右键游戏，选择「管理 → 浏览本地文件」，把打开的目录传给补丁：

```powershell
py -3 patch.py --game-dir "D:\SteamLibrary\steamapps\common\Social Democracy An Alternate History"
```

## 恢复原版

关闭游戏后，执行 `py -3 patch.py --restore`。如果安装时指定了 `--game-dir`，恢复时也传入同一路径。补丁的备份位于游戏目录下的 `resources/app.asar.zh-original`。也可以通过 Steam 的「验证游戏文件完整性」恢复原版。

补丁校验原版资源包的 SHA-256，只支持上面列出的 Windows Steam 构建。它在本地生成中文资源包并保留原版备份。仓库包含译文和安装工具，游戏本体由 Steam 提供。

## 原作与原汉化

- 原作作者 **Autumn Chen**。[Steam 游戏页面](https://store.steampowered.com/app/3083910/)
- 原简体中文汉化作者 **Li Ching Yuan（@chingyuanli）**。本补丁沿用其译文，参考 `new` 分支提交 `5959239`。旧汉化采用 MIT 许可证，本项目随附原版权声明。[原汉化仓库](https://github.com/chingyuanli/social_democracy_alternate_history_chinese) · [参考提交](https://github.com/chingyuanli/social_democracy_alternate_history_chinese/commit/59592397044cf2cb62634b9b8e5f4bf3a9e113a2) · [MIT 许可证](LICENSE)
