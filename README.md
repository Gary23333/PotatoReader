# PotatoReader 🥔

给 Kindle 做了一只土豆书架，顺手接上了西红柿平台。土豆负责摆书，西红柿和 XX 读书负责供书目，Kindle 负责让你把「最后一章」说上三遍。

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
- **XX 读书** — 把官方 Skill 取得的个人书架、推荐、搜索结果和目录导入同一套界面。带官方链接的书可用手机扫码打开。

## 用了什么

| 组件 | 用途 |
| --- | --- |
| [KOReader](https://github.com/koreader/koreader) + Lua / LuaJIT | Kindle 上的原生界面、排版、分页和电纸屏刷新 |
| [西红柿内容插件 v2.16.36](https://github.com/hesan1232/fanqie.koplugin/releases/tag/v2.16.36) | 书城、书架、登录和正文。本项目提供四份兼容修改，完整依赖从上游安装 |
| [XX 读书官方 Skill](https://github.com/Tencent/WeChatReading/tree/main/skills) | 取得自己的书架、推荐、搜索或目录数据，再保存为 JSON 导入 Kindle |
| [SimpleUI](https://github.com/doctorhetfield-cmd/simpleui.koplugin) | 控制中心的交互参考，运行 PotatoReader 无需安装它 |
| Vite + JavaScript + CSS | 浏览器交互原型，使用演示数据 |
| Python + Lupa + LuaJIT | 本地 Lua 语法检查和行为测试 |

## 在哪里测试过

| 环境 | 结果 |
| --- | --- |
| **Kindle Basic 3**（KOReader 识别为 `KindleBasic3`，600 × 800），**KOReader v2026.07.1**，西红柿插件 **2.16.36** | 2026-12-07 真机验证了自动进书架、最近阅读、真实书城和搜索、书籍详情和目录、续读、滑动手势、排版实时预览及原生全局设置。通过触摸输入、KOReader Inspector 和 SSH 核对结果 |
| **同一台 Kindle，2026-12-08** | 升级后核对 32 个文件，重启 KOReader 自动回到原书架。让西红柿二维码自然过期两次，确认第一次自动换码，第二次自动收起，随后能打开 XX 读书导入页、西红柿书城和最近阅读，再返回书架 |
| **Kindle（LuaJIT），2026-12-08** | 当时的 9 套测试、536 项断言全部通过。覆盖首次引导、扫码超时和取消、旧请求回调、书架、书城、阅读和排版。此后新增的有声书、MiMo 朗读和蓝牙套件，设备端结果尚未记录 |
| **macOS（Lupa / Lua 5.1），2026-12-12** | 13 套测试、955 项断言全部通过，另有 31 个生产 Lua 文件的 LuaJIT 语法检查。新增套件覆盖有声书播放与预加载、MiMo 纯朗读、蓝牙和 XX 读书导入。部署脚本由 20 项自动检查覆盖：未挂载、未装和已装西红柿插件、重复安装、目录里的 `._*` 垃圾文件、输入缺失时保留旧版本 |
| **macOS** | 通过 Vite 生产构建和 Chrome 界面走查。仓库配置了 GitHub Actions，在推送到 main 和拉取请求时运行 `tests/run_all.py` 与浏览器原型构建 |

真机沿用已有账号。测试时让二维码自己过期，没有重新绑定账号。XX 读书的导入测试使用独立临时目录，未使用个人书单或 API Key。

## 从 Kindle 原系统到 KOReader

> **安装前提：Kindle 必须已越狱。** 请先确认机型和固件版本，并完成对应的越狱后设置，再安装 KOReader 和 PotatoReader。

KOReader 是从 Kindle 原系统里启动的阅读器。退出 KOReader 后会回到 Kindle 界面。已经能打开 KOReader 的话，可以直接跳到[安装 PotatoReader](#安装-potatoreader)。

1. **确认机型和固件。** 在 Kindle 的「设置 → 设备选项 → 设备信息」查看型号和固件版本。先用 USB 备份自己放进去的书和文档。
2. **准备第三方应用启动环境。** KOReader 的 Kindle 版要求设备已越狱，并完成对应的后续设置。可用的方式取决于机型和当前固件。 [KOReader 官方 Kindle 安装指南](https://github.com/koreader/koreader/wiki/Installation-on-Kindle-devices)
3. **安装 KOReader。** 已有 Kindle Package Manager（KPM）时，在 Kindle 搜索栏执行 `;kpm install koreader`。也可以用电脑下载适配设备的 Kindle ZIP，将解压出的 `koreader/` 和 `extensions/` 放到 Kindle 的 USB 根目录，再按设备已有的启动环境选择书库启动器、KUALA 或 KUAL。 [官方发行包](https://github.com/koreader/koreader/releases) · [官方安装方式](https://github.com/koreader/koreader/wiki/Installation-on-Kindle-devices#installation)
4. **第一次启动。** 安全弹出 Kindle，从原系统书库打开 `KOReader Launcher`。如果使用 KUALA 或 KUAL，就从它的菜单选「KOReader → Start KOReader」。进入 KOReader 文件管理器后，可以先打开一本本地 EPUB 测试翻页。 [KOReader 官方使用手册](https://koreader.rocks/user_guide/)
5. **再装 PotatoReader。** 退出 KOReader、重新连接 USB，按下一节安装。确认 USB 根目录能看到 `koreader/plugins/`，这是安装脚本要写入的位置。

我们真机走的是 **Kindle 书库 → KOReader Launcher → KOReader v2026.07.1** 这条路线。 [实测版本的发行页](https://github.com/koreader/koreader/releases/tag/v2026.07.1)

## 安装 PotatoReader

1. 准备一台已安装 KOReader 的 Kindle。需要接入西红柿时，再安装上表链接的内容插件 v2.16.36。退出 KOReader，用 USB 挂载设备。
2. 如果装了西红柿内容插件，先备份设备的 `koreader/plugins/fanqie.koplugin`。脚本会给它替换四个 Lua 文件。PotatoReader 插件和自动启动补丁可以单独安装。
3. 在本仓库根目录运行下面的命令，把路径换成设备的实际挂载点。弹出设备，再启动 KOReader。

```sh
./03-custom/deploy_unified.sh /Volumes/Kindle
```

要临时关闭自动进书架，可以在 Kindle 根目录创建空文件 `unified_autostart.off`。重启后仍可从 KOReader 工具菜单打开 **PotatoReader**。首次打开时可以从欢迎页连接西红柿或 XX 读书，也可以选择「跳过」。首次引导里可以接着配置两个来源，再点「进入书架」。已完成引导的设备直接进入书架。之后也可以从「书架操作 → 内容源状态」管理来源。升级西红柿上游插件可能覆盖这四份文件，请先核对版本兼容性。

从 PotatoReader 扫码登录西红柿时，二维码首次过期会自动换一张。再次过期会收起二维码，短暂提示后即可重新点选登录。息屏时不会自动换码。

想启用自定义息屏图，可以把自己的图片放在 Kindle 根目录的 `screensaver/sleep-cat.png`，再把 `03-custom/patches/2-fanqie-screensaver.lua` 复制到设备的 `koreader/patches/`。补丁首次生效后会保留后续手动设置。

## 导入 XX 读书

1. 从欢迎页的书源入口，用手机扫描二维码打开官方授权页。登录后，把 API Key 配置到[官方 Skill](https://github.com/Tencent/WeChatReading) 中。
2. 用[官方 Skill](https://github.com/Tencent/WeChatReading) 查看自己的书架，请运行 Skill 的助手把 `/shelf/sync` 返回的 `books` 保存为 `weread.json`。只导入书架时，一份形如 `{"books":[...]}` 的 JSON 即可。
3. 也可在同一份文件里放入个性化推荐、书城搜索和目录。把 `/book/recommend` 的响应放进 `recommendations`，把 `/store/search` 的响应放进 `catalog`。如果已把搜索结果整理成书目，也可以直接放进示例中的 `catalog.books`。目录使用 `/book/chapterinfo` 返回的 `bookId` 和 `chapters`。
4. 把文件复制到 Kindle 的 USB 根目录。关闭授权二维码后，可在欢迎页再次点该入口导入书架。也可以在「书架操作 → 内容源状态 → 导入 XX 读书数据」中进行，长按 JSON 文件并确认。两种来源同时可用时，从底栏「书城」选择要打开的来源。

完整格式示例，书名和编号仅用于演示：

```json
{
  "version": 1,
  "shelf": {
    "books": [{"bookId": "1", "title": "纸上星河", "author": "示例作者"}]
  },
  "recommendations": {
    "books": [{"bookId": "2", "title": "雾隐山城", "author": "示例作者"}]
  },
  "catalog": {
    "books": [{"bookId": "3", "title": "春日来信", "author": "示例作者"}]
  },
  "chapters": [
    {"bookId": "1", "chapters": [{"chapterUid": 1, "title": "序章", "level": 1}]}
  ]
}
```

可将官方响应里的 `intro`、`category`、`readUpdateTime`、`finishReading`、`readerLink` 或 `deepLink` 一起保存。文件只需要书籍元数据。账号授权留在官方 Skill 一侧，导入不需要 API Key。最新数据通过再次导入更新，旧数据也可从同一菜单清除。

XX 读书书城展示已导入的推荐，搜索覆盖导入的全部书目。目录可浏览，正文通过官方 HTTPS 链接扫码后在手机上阅读。这一版使用封面占位，暂不提供在线搜全站、正文下载或进度回传。

## 听有声书

从 Kindle 版 PotatoReader 的底栏进入「有声书」。播放依赖 [Audiobook Read-Along](https://github.com/stradichenko/audiobook.koplugin)，Kindle Basic 3 可通过已连接的蓝牙耳机输出。

打开较长的有声书目录时，PotatoReader 只检查当前屏幕上的章节是否已缓存。在 Kindle Basic 3 上用 1,500 章的模拟目录测试，首屏文件检查从 1,500 次降到 12 次，后台处理耗时从 804 毫秒降到 247 毫秒，墨水屏刷新时间另计。

- 打开「播放音频文件」后点按文件即可播放。进入有声书文件夹，再点「选择当前文件夹」即可打开目录。本地音频按文件名排序，建议用 `001.mp3`、`002.mp3` 这样的编号开头。
- 从「书籍详情 → 听这本书」或阅读工具栏进入，可为书籍关联音频文件夹。不同来源的同名书分别保存关联。解除关联会保留文件。
- 本地文件、预制章节和 MiMo 纯朗读共用播放页。点按进度条可以跳转，支持切段、前后 15 秒、播放列表、音量和倍速。返回可收起播放页，在「有声书」顶部重新打开。播放器有已保存的进度时，可以选择续听或从头播放。
- 「有声书预加载」默认关闭，也可选择接下来 1 章或 3 章。点播时会先打开当前章，然后用 Wi-Fi 逐章下载可用的后续音频。下载完成的音频保存在同一个文件夹，可离线播放。

音频服务可在书的文件夹提供 `chapters.json`。章节顺序由清单决定。每章的 `file` 是对应的本地文件名，已在设备上的章节可以省略 `url`。提供 URL 时使用已经生成的音频的 HTTPS 直链，单文件下载上限为 64 MiB。导演和语音合成由云端流程负责。

```json
{
  "title": "示例有声书",
  "chapters": [
    { "title": "第一章", "file": "001.mp3" },
    { "title": "第二章", "file": "002.mp3", "url": "https://example.com/audio/002.mp3" }
  ]
}
```

### 蓝牙连接

从下拉面板、「有声书」、播放页右上角或「纯朗读」进入。打开蓝牙，把耳机或音箱置于配对模式，点「搜索附近设备」。搜索完成后，点设备名称发起配对。已配对的设备可以直接连接或断开。音频输出显示「已就绪」时再开始播放。

不同 Kindle 固件开放的蓝牙接口有差异。如果需要配对码或搜索无结果，可从页面底部确认退出到原厂系统完成配对。网页原型只模拟蓝牙和播放交互。

### 生成有声书与边看边听

1. 在普通书架点开西红柿书籍，选「生成有声书」，再选一章和朗读音色。确认页显示字数、段数和本次需合成的段数。确认后才会将未缓存的文字发给 MiMo。生成时可以不连接耳机。仅导入书目信息的 XX 读书书籍没有正文，仍可关联本地音频。
2. 在底栏点「有声书 → 有声书架」，按书名、章节或版本查找已保存的内容。选「播放有声书」可直接重听，选「边看边听」可同时看文字。旧缓存中没有书名和原文的音频归入「未归档的朗读片段」，仅支持播放。
3. 在西红柿正文底栏点「边看边听」，可以朗读当前页或从本章开头朗读。跟读页按 MiMo 音频段切换原文，带时间字幕的版本按字幕切换。可暂停、跳到上一段或下一段，也可切换到普通播放器。跟读页独立显示文字，不修改电子书的翻页进度。

完整音频、对应文字和书目索引保存在 KOReader 数据目录的 `potatoreader-audio/`。离线重听无需密钥。备份或迁移时请保留整个目录，避免公开含有私人阅读内容的文件。不同章节可能共用相同的音频文件。

### MiMo 纯朗读

适合教材、历史和科普读物。使用[小米官方语音合成接口](https://mimo.mi.com/docs/zh-CN/api/audio/tts-post)的 `mimo-v2.5-tts`，按原文顺序用同一音色朗读。跳过导演模型、分角色和音效处理。

1. 打开「有声书 → 纯朗读」，输入小米 MiMo API Key，选择默认、白桦、茉莉、苏打或冰糖。连接蓝牙后可用内置科普短句试听。
2. 在西红柿阅读栏点「纯朗读」，选择当前页或从头朗读本章。其他可重排的书籍可在 KOReader 工具菜单打开「纯朗读 · MiMo」。也可以长按选中文字，再点「纯朗读」。仅有图片且无法选中文字的页面不支持识别。
3. 核对字数和待生成段数后再确认。每段最多 220 个字符，单次最多 80 段。待生成的文字会发往小米并按用量计费。仅在有权提交原文时使用。全部片段就绪后通过 Audiobook Read-Along 播放。返回或停止会取消余下任务，已经发出的请求仍可能计费。

设备需要支持 HTTPS 的 `curl` 和有效的 CA 证书。密钥以明文保存在 KOReader 设置目录的 `potatoreader-mimo.key`，页面可移除密钥。请勿公开设备备份或开放无密码的网络访问。试听和未完成的音频片段缓存在 `cache/potatoreader-tts/`，同一原文、音色和朗读设置可离线复用。更换音色需要重新合成。清理缓存前请先停止播放并备份要保留的旧片段。清理该缓存目录会保留已归档的有声书。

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

PotatoReader 以 [GPL-3.0-only](LICENSE) 发布。西红柿适配所用的四份 Lua 文件基于 [hesan1232 的上游插件](https://github.com/hesan1232/fanqie.koplugin)，保留其 GPL-3.0 许可。KOReader 和其他独立依赖各自使用上游许可证。
