# 诗在桌面

让古典诗词与风景，留在 Mac 桌面。

- [应用介绍](https://anxiwei.github.io/poetry-desktop/)
- [下载 App](https://github.com/anxiwei/poetry-desktop/releases/latest)

4,554 首离线诗词，220 位诗人与词人，八种依据诗意切换的画境。支持收藏、自选诗词和字体、字重、位置调整。

## 安装

当前版本 v1.4，适用于 Apple 芯片 Mac、macOS 13 或更新版本。下载 Releases 中的 `poetry-desktop-macos-arm64.zip`，解压后把「诗在桌面.app」拖入「应用程序」。

应用尚未使用 Apple Developer ID 签名，也未完成 Apple 公证。首次打开可能遇到系统提醒，请先阅读安装说明及 [Apple 官方说明](https://support.apple.com/zh-cn/102445)。

## 从源码构建

macOS 应用当前源码版本为 v1.4.1。使用 Apple 芯片 Mac，安装 Xcode 命令行工具，并确保可以运行 `python3`。在仓库根目录执行：

```bash
bash Scripts/build.sh
bash Scripts/test.sh
```

构建完成后，在 Finder 中打开 `outputs/诗在桌面.app`。构建脚本使用仓库中的应用图标，并为应用添加临时签名。修改图标绘制代码后，可在 macOS 图形会话中运行 `POETRY_REGENERATE_ICON=1 bash Scripts/build.sh` 生成新图标。

Swift 源码在 [Sources/](Sources/)，离线诗库随仓库提供，见 [Resources/](Resources/)。修复问题或改进功能可通过 Pull Request 提交。

## 诗词来源

诗词来自 [chinese-poetry/chinese-poetry](https://github.com/chinese-poetry/chinese-poetry)。相关许可见 [诗库许可](Resources/CORPUS-LICENSE.txt)。

## 网站发布

GitHub Pages 的发布源为 `main` 分支的 `/docs` 目录。网页和 Releases 均公开，访客无需账户。
