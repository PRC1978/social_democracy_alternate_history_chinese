# 社会民主主义：架空历史 · Steam 简体中文补丁

适用于 Windows Steam 版《Social Democracy: An Alternate History》**1.5.0**，Steam Build ID **25972762**。包括中文界面、剧情、卡牌和事件文本。已对照英文校对难度设置、侧栏、民调、党派资料、两次总统选举、国会选举结果与组阁选项、主要后期事件、结局和成就说明。其他事件和卡牌仍可能包含未经逐条校对的译文。

## 安装

1. 关闭游戏，前往 [GitHub 发布页](https://github.com/PRC1978/social_democracy_alternate_history_chinese/releases/latest)，下载名称以 `-windows.zip` 结尾的文件，并解压整个 ZIP。
2. 双击解压目录里的 **Install-zh.cmd**。安装程序使用 Windows 自带的 PowerShell，启动时会检查 GitHub 上的新版本。
3. 从 Steam 启动游戏。首次启动默认使用中文，也可以在「设置 → 语言」选择「简体中文」。切换语言会重新开始当前游戏，请先保存。

安装程序会查找 Steam 库。如果没有找到，在 Steam 库中右键游戏，点击「管理 → 浏览本地文件」，将打开的游戏目录路径粘贴到提示框，也可以把游戏文件夹拖到 `Install-zh.cmd` 上。

## 显示党派中文名

简体中文模式下，侧栏的「概况」「政治」「民调」会在党派简称后显示中文名，例如 `KPD（共产党）`。在「设置 → 显示党派中文名」可随时开关。开关默认开启，设置会保留到下次启动。

## 从旧补丁升级

从 v1.0.5 起，保留解压后的补丁目录即可。以后关闭游戏并双击同一个 **Install-zh.cmd**，它会检查更新，有新版时下载并校验，然后安装。新版下载过一次后可从缓存使用，网络不可用时会使用已缓存或随附的补丁。

v1.0.4 及更早的安装脚本需要换用一次 v1.0.5 或更新的安装包。升级会使用原版备份。如果缺少备份，请先通过 Steam 验证游戏文件完整性，再安装。

## 恢复原版

关闭游戏后，双击 **Restore-original.cmd**。备份位于游戏目录下的 `resources/app.asar.zh-original`。也可以通过 Steam 的「验证游戏文件完整性」恢复原版。

安装程序会校验原版资源包，只支持上面列出的 Windows Steam 构建。补丁包包含差分数据、安装脚本和原版权信息。

## 原作与原汉化

- 原作作者 **Autumn Chen**。[Steam 游戏页面](https://store.steampowered.com/app/3083910/)
- 原简体中文汉化作者 **Li Ching Yuan（@chingyuanli）**。本补丁沿用其译文，参考 `new` 分支提交 `5959239`。旧汉化采用 MIT 许可证，补丁包随附原版权声明。[原汉化仓库](https://github.com/chingyuanli/social_democracy_alternate_history_chinese) · [参考提交](https://github.com/chingyuanli/social_democracy_alternate_history_chinese/commit/59592397044cf2cb62634b9b8e5f4bf3a9e113a2) · [MIT 许可证](LICENSE)
