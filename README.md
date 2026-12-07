# PotatoReader 🥔

给 Kindle 做了一只土豆书架，顺手接上了西红柿平台。土豆负责摆书，西红柿负责供书，Kindle 负责让你把「最后一章」说上三遍。

## 界面截图

以下是公开版浏览器原型的截图，使用演示数据。

| PotatoReader 书架 | 西红柿书城 | 沉浸阅读 |
| --- | --- | --- |
| ![PotatoReader 六宫格书架](docs/screenshots/bookshelf.png) | ![西红柿书城热门阅读榜](docs/screenshots/store.png) | ![收起上下栏的沉浸阅读界面](docs/screenshots/reader.png) |

## 这颗土豆能做什么

- **书架和最近阅读** — 封面每屏六本，书架支持搜索和刷新。网络掉线时还能看上次缓存的书架。
- **西红柿书城** — 有精选、巅峰榜、分类和搜索，点进书籍详情可继续阅读、翻目录，或安排离线缓存。
- **沉浸阅读** — 默认收起上下栏，上滑呼出阅读栏，下滑打开控制中心。字号、行距和页边距边调边看，调完接着读。
- **离线缓存** — 可从阅读进度之后缓存 10、20 或 30 章，跳过已经缓存的章节。
- **XX 读书** — 预留了内容源适配位置，目前待接入。

## 用了什么

| 组件 | 用途 |
| --- | --- |
| [KOReader](https://github.com/koreader/koreader) + Lua / LuaJIT | Kindle 上的原生界面、排版、分页和电纸屏刷新 |
| [西红柿内容插件 v2.16.36](https://github.com/hesan1232/fanqie.koplugin/releases/tag/v2.16.36) | 书城、书架、登录和正文。本项目提供三份兼容修改，完整依赖从上游安装 |
| [SimpleUI](https://github.com/doctorhetfield-cmd/simpleui.koplugin) | 控制中心的交互参考，运行 PotatoReader 无需安装它 |
| Vite + JavaScript + CSS | 浏览器交互原型，使用演示数据 |
| Python + Lupa + LuaJIT | 本地 Lua 语法检查和行为测试 |

## 在哪里测试过

| 环境 | 结果 |
| --- | --- |
| **Kindle Basic 3**（KOReader 识别为 `KindleBasic3`，600 × 800），**KOReader v2026.07.1**，西红柿插件 **2.16.36** | 2026-12-07 真机验证了自动进书架、最近阅读、真实书城和搜索、书籍详情和目录、续读、滑动手势、排版实时预览及原生全局设置。通过触摸输入、KOReader Inspector 和 SSH 核对结果 |
| **macOS** | 公开版通过 LuaJIT 语法检查、7 套 Lua 测试共 290 项断言，以及 Vite 生产构建 |

真机走查覆盖三档缓存参数、缓存任务记录和扫码登录入口。此次走查沿用了已有账号和缓存记录。公开版改名和安装脚本在本地复验，真机记录来自改名前的版本。

## 装到 Kindle

1. 准备一台已安装 KOReader 的 Kindle，并安装上表链接的西红柿内容插件 v2.16.36。退出 KOReader，用 USB 挂载设备。
2. 备份设备的 `koreader/plugins/fanqie.koplugin`。安装脚本会替换其中的三个 Lua 文件，并写入 PotatoReader 插件与自动启动补丁。
3. 在本仓库根目录运行下面的命令，把路径换成设备的实际挂载点。弹出设备，再启动 KOReader。

```sh
./03-custom/deploy_unified.sh /Volumes/Kindle
```

要临时关闭自动进书架，可以在 Kindle 根目录创建空文件 `unified_autostart.off`。重启后仍可从 KOReader 工具菜单打开 **PotatoReader**。内容源需要登录时，从「书架操作 → 内容源状态」打开扫码入口。升级西红柿上游插件可能覆盖这三份文件，请先核对版本兼容性。

想启用自定义息屏图，可以把自己的图片放在 Kindle 根目录的 `screensaver/sleep-cat.png`，再把 `03-custom/patches/2-fanqie-screensaver.lua` 复制到设备的 `koreader/patches/`。补丁首次生效后会保留后续手动设置。

## 没有 Kindle 也能摸摸土豆

```sh
cd app
npm ci
npm run dev
```

运行 Lua 测试需要把 `luajit` 加入 `PATH`，也可以用环境变量 `LUAJIT` 指定可执行文件。

```sh
python3 -m pip install -r tests/requirements-test.txt
python3 tests/run_all.py
```

## 许可证

PotatoReader 以 [GPL-3.0-only](LICENSE) 发布。西红柿适配所用的三份 Lua 文件基于 [hesan1232 的上游插件](https://github.com/hesan1232/fanqie.koplugin)，保留其 GPL-3.0 许可。KOReader 和其他独立依赖各自使用上游许可证。
