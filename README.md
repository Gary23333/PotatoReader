# PotatoReader 🥔

给 Kindle 做的一只土豆书架：一个 [KOReader](https://github.com/koreader/koreader) 插件，把西红柿、XX 读书的书目、有声书和 MiMo 朗读收进同一个六宫格界面，为 600 × 800 的电纸屏（Kindle Basic 3）调过。

> 状态：能在真机上日常使用。2026-12 的这一批新功能（角标、续读手势、阅读栏、睡眠定时、筛选置顶、追更缓存、夜间反色）目前只通过了自动化测试，**还没有在 Kindle 上逐项验证**，详见[已知限制](#已知限制与待办)。

## 界面截图

以下是公开版浏览器原型的截图，使用演示数据，不含最近新增的角标、进度条和播放条。

| PotatoReader 书架 | 西红柿书城 | 沉浸阅读 |
| --- | --- | --- |
| ![PotatoReader 六宫格书架](docs/screenshots/bookshelf.png) | ![西红柿书城热门阅读榜](docs/screenshots/store.png) | ![收起上下栏的沉浸阅读界面](docs/screenshots/reader.png) |

## 功能

### 书架

- **六宫格书架**：每屏六本，封面下是细进度条、两行书名和「已读章数/总章数」。网络掉线时仍能看上次缓存的书架。
- **角标**：作者更新晚于你上次阅读的连载书，封面右上角有「更新」；已置顶的书左上角有「顶」。
- **点按续读**：读过的书点封面直接接着读，长按进详情页；没读过的书点按和长按都进详情。第一次点按会提示一次。
- **筛选与置顶**：「排序与筛选」里可按 在读 / 未读 / 已读完 / 有更新 / 已缓存 筛选；详情页可把书置顶，置顶的书不论怎么排序都在最前。
- **页码跳转**：点底部「1–6 / 171 本」直接输入页码，藏书多时不必一页页翻。
- **搜索、排序、最近阅读**：书名 / 作者 / 内容源搜索；按最近阅读、加入顺序、书名、进度、内容源排序。

### 阅读

- **沉浸阅读**：默认收起上下栏，上滑呼出阅读栏，下滑打开控制中心。第一次进入正文会提示一次。
- **阅读栏**：`目录 · ‹上一章 · 下一章› · 排版 · 听`。进度行显示「第 336/513 章」和全书百分比。
- **排版**：字号、行距、页边距边调边看，调完接着读。

### 听

- **「听」入口**：阅读栏里的「听」合并了 有声书、纯朗读、边看边听 和 有声书架。书籍详情页的「听书」同理。
- **统一播放页**：本地音频、预制章节和 MiMo 朗读共用一个播放页，支持切段、前后 15 秒、播放列表、音量、倍速。
- **正在播放条**：有声音在播放时，书架底栏上方常驻「正在播放 · 曲目名」，点按回到播放页。
- **睡眠定时**：播放页里选 15 / 30 / 60 分钟，到点自动停止播放。
- **蓝牙**：Kindle 上可在界面内搜索、配对、连接耳机或音箱。

### 缓存与来源

- **离线缓存**：从当前进度之后缓存 10 / 20 / 30 章，跳过已缓存章节。
- **追更缓存**（默认关闭）：在「书架操作 → 追更缓存」打开后，连上 Wi-Fi 时自动缓存你正在读的那本书的后续 10 章。同一本书 6 小时内只触发一次，读完的书不缓存，静默进行，进度在「缓存任务」查看。
- **西红柿**：书城（精选、巅峰榜、分类、搜索）、书架、登录、正文，来自上游内容插件。
- **XX 读书**：把官方 Skill 取得的个人书架、推荐、搜索结果和目录导入同一套界面；带官方链接的书可用手机扫码打开。

### 控制中心

书架顶部下拉：Wi-Fi、蓝牙、听书、书架操作、全局设置、**夜间反色**、全刷、息屏，以及前光滑块。

### 提示语

出错时显示中文原因（例如「西红柿内容插件未安装或未启用」「网络响应太慢，请稍后重试」），不再露出 `fanqie_unavailable` 之类的内部错误码。

## 手势速查

| 位置 | 操作 | 效果 |
| --- | --- | --- |
| 书架 | 点封面 | 读过的书直接续读；没读过的进详情 |
| 书架 | 长按封面 | 书籍详情（目录、缓存、听书、简介、置顶） |
| 书架 | 点页码文字 | 输入页码跳转 |
| 书架 | 左右滑 | 翻页 |
| 书架顶部 | 下滑 | 控制中心 |
| 正文 | 上滑 | 显示 / 收起阅读栏 |
| 正文 | 下滑 | 控制中心 |

## 用了什么

| 组件 | 用途 |
| --- | --- |
| [KOReader](https://github.com/koreader/koreader) + Lua / LuaJIT | Kindle 上的原生界面、排版、分页和电纸屏刷新 |
| [西红柿内容插件 v2.16.36](https://github.com/hesan1232/fanqie.koplugin/releases/tag/v2.16.36) | 书城、书架、登录和正文。本项目提供四份兼容修改，完整依赖从上游安装 |
| [XX 读书官方 Skill](https://github.com/Tencent/WeChatReading/tree/main/skills) | 取得自己的书架、推荐、搜索或目录数据，再保存为 JSON 导入 Kindle |
| [Audiobook Read-Along](https://github.com/stradichenko/audiobook.koplugin) | 有声书与朗读的播放 |
| [小米 MiMo 语音合成](https://mimo.mi.com/docs/zh-CN/api/audio/tts-post) | 纯朗读与生成有声书 |
| [SimpleUI](https://github.com/doctorhetfield-cmd/simpleui.koplugin) | 控制中心的交互参考，运行 PotatoReader 无需安装它 |
| Vite + JavaScript + CSS | 浏览器交互原型，使用演示数据 |
| Python + Lupa + LuaJIT | 本地 Lua 语法检查和行为测试 |

## 测试情况

| 环境 | 结果 |
| --- | --- |
| **Kindle Basic 3**（KOReader 识别为 `KindleBasic3`，600 × 800），**KOReader v2026.07.1**，西红柿插件 **2.16.36** | 2026-12-07 真机验证：自动进书架、最近阅读、真实书城和搜索、书籍详情和目录、续读、滑动手势、排版实时预览、原生全局设置。通过触摸输入、KOReader Inspector 和 SSH 核对 |
| **同一台 Kindle，2026-12-08** | 升级后核对 32 个文件，重启 KOReader 自动回到原书架。让西红柿二维码自然过期两次，确认第一次自动换码、第二次自动收起，随后能打开 XX 读书导入页、西红柿书城和最近阅读，再返回书架 |
| **Kindle（LuaJIT），2026-12-08** | 当时 9 套测试、536 项断言全部通过。此后新增的有声书、MiMo 朗读、蓝牙套件，以及 2026-12-12 起的功能批次，设备端结果尚未记录 |
| **macOS（Lupa / Lua 5.1），2026-12-12** | **15 套测试、1174 项断言**全部通过，另有全部生产 Lua 文件的 LuaJIT 语法检查。部署脚本由 20 项自动检查覆盖：未挂载、未装和已装西红柿插件、重复安装、`._*` 垃圾文件、输入缺失时保留旧版本 |
| **macOS** | Vite 生产构建和 Chrome 界面走查。仓库配置了 GitHub Actions，在推送到 main 和拉取请求时运行 `tests/run_all.py` 与浏览器原型构建（配置已就绪，尚未在 GitHub 上跑过） |

真机沿用已有账号。测试时让二维码自己过期，没有重新绑定账号。XX 读书的导入测试使用独立临时目录，未使用个人书单或 API Key。

自动化测试用 Lua 桩模拟 KOReader 控件，能验证逻辑和布局数据，但**不能代替真机**对排版、手势手感和电纸屏刷新的检验。

## 从 Kindle 原系统到 KOReader

> **安装前提：Kindle 必须已越狱。** 请先确认机型和固件版本，并完成对应的越狱后设置，再安装 KOReader 和 PotatoReader。

KOReader 是从 Kindle 原系统里启动的阅读器，退出后回到 Kindle 界面。已经能打开 KOReader 的话，直接跳到[安装 PotatoReader](#安装-potatoreader)。

1. **确认机型和固件。** 在 Kindle 的「设置 → 设备选项 → 设备信息」查看型号和固件版本。先用 USB 备份自己放进去的书和文档。
2. **准备第三方应用启动环境。** KOReader 的 Kindle 版要求设备已越狱并完成后续设置，可用的方式取决于机型和固件。参见 [KOReader 官方 Kindle 安装指南](https://github.com/koreader/koreader/wiki/Installation-on-Kindle-devices)。
3. **安装 KOReader。** 已有 Kindle Package Manager（KPM）时，在 Kindle 搜索栏执行 `;kpm install koreader`。也可以用电脑下载适配设备的 Kindle ZIP，把解压出的 `koreader/` 和 `extensions/` 放到 Kindle 的 USB 根目录，再按已有的启动环境选择书库启动器、KUALA 或 KUAL。[官方发行包](https://github.com/koreader/koreader/releases)
4. **第一次启动。** 安全弹出 Kindle，从原系统书库打开 `KOReader Launcher`（或在 KUALA / KUAL 里选「KOReader → Start KOReader」）。进入文件管理器后，可先打开一本本地 EPUB 测试翻页。[KOReader 使用手册](https://koreader.rocks/user_guide/)
5. **再装 PotatoReader。** 退出 KOReader、重新连接 USB，按下一节安装。确认 USB 根目录能看到 `koreader/plugins/`。

我们真机走的是 **Kindle 书库 → KOReader Launcher → KOReader v2026.07.1**。[实测版本的发行页](https://github.com/koreader/koreader/releases/tag/v2026.07.1)

## 安装 PotatoReader

1. 准备一台已安装 KOReader 的 Kindle。需要接入西红柿时，再安装上表链接的内容插件 v2.16.36。退出 KOReader，用 USB 挂载设备。
2. 如果装了西红柿内容插件，先备份设备上的 `koreader/plugins/fanqie.koplugin`。脚本会替换其中四个 Lua 文件。PotatoReader 插件和自动启动补丁可单独安装。
3. 在本仓库根目录运行下面的命令，路径换成设备的实际挂载点。弹出设备，再启动 KOReader。

```sh
./03-custom/deploy_unified.sh /Volumes/Kindle
```

脚本先把新版本放到临时目录并校验，再整体替换；任一步失败会保留旧版本。

要临时关闭自动进书架，在 Kindle 根目录创建空文件 `unified_autostart.off`；重启后仍可从 KOReader 工具菜单打开 **PotatoReader**。首次打开时可以从欢迎页连接西红柿或 XX 读书，也可以「跳过」；之后在「书架操作 → 内容源状态」管理来源。升级西红柿上游插件可能覆盖那四份文件，请先核对版本兼容性。

从 PotatoReader 扫码登录西红柿时，二维码首次过期会自动换一张，再次过期会收起二维码，之后可重新点选登录。息屏时不会自动换码。

想用自定义息屏图，把图片放在 Kindle 根目录的 `screensaver/sleep-cat.png`，再把 `03-custom/patches/2-fanqie-screensaver.lua` 复制到设备的 `koreader/patches/`。补丁首次生效后会保留后续手动设置。

## 导入 XX 读书

1. 从欢迎页的书源入口，用手机扫描二维码打开官方授权页。登录后，把 API Key 配置到[官方 Skill](https://github.com/Tencent/WeChatReading) 中。
2. 用官方 Skill 查看自己的书架，让助手把 `/shelf/sync` 返回的 `books` 保存为 `weread.json`。只导入书架时，一份形如 `{"books":[...]}` 的 JSON 即可。
3. 也可在同一份文件里放入个性化推荐、书城搜索和目录：把 `/book/recommend` 的响应放进 `recommendations`，把 `/store/search` 的响应放进 `catalog`；已整理成书目的搜索结果可直接放进 `catalog.books`。目录使用 `/book/chapterinfo` 返回的 `bookId` 和 `chapters`。
4. 把文件复制到 Kindle 的 USB 根目录。关闭授权二维码后，在欢迎页再点该入口即可导入；也可以在「书架操作 → 内容源状态 → 导入 XX 读书数据」里长按 JSON 文件并确认。两种来源同时可用时，从底栏「书城」选择要打开的来源。

完整格式示例（书名和编号仅用于演示）：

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

可把官方响应里的 `intro`、`category`、`readUpdateTime`、`finishReading`、`readerLink` 或 `deepLink` 一起保存。文件只需要书籍元数据，账号授权留在官方 Skill 一侧，导入不需要 API Key。最新数据通过再次导入更新，旧数据也可从同一菜单清除。

XX 读书书城展示已导入的推荐，搜索覆盖导入的全部书目。目录可浏览，正文通过官方 HTTPS 链接扫码后在手机上阅读。这一版使用封面占位，暂不提供在线搜全站、正文下载或进度回传。

## 听有声书

从底栏进入「有声书」。播放依赖 [Audiobook Read-Along](https://github.com/stradichenko/audiobook.koplugin)，Kindle Basic 3 可通过已连接的蓝牙耳机输出。

- 「播放音频文件」里点按文件即可播放；进入有声书文件夹后点「选择当前文件夹」可打开目录。本地音频按文件名排序，建议用 `001.mp3`、`002.mp3` 这样的编号开头。
- 在「书籍详情 → 听书 → 本地有声书」或阅读栏「听 → 有声书」里可为书籍关联音频文件夹。不同来源的同名书分别保存关联，解除关联不会删除文件。
- 播放页支持点按进度条跳转、切段、前后 15 秒、播放列表、音量、倍速和**睡眠定时**。返回会收起播放页，书架底部的「正在播放」条或「有声书」顶部可重新打开。有已保存进度时可选续听或从头播放。
- 「有声书预加载」默认关闭，可选接下来 1 章或 3 章：先打开当前章，再用 Wi-Fi 逐章下载后续音频，保存在同一文件夹，可离线播放。
- 打开较长目录时只检查当前屏幕上的章节是否已缓存。在 Kindle Basic 3 上用 1,500 章模拟目录测试，首屏文件检查从 1,500 次降到 12 次，后台处理耗时从 804 毫秒降到 247 毫秒（墨水屏刷新另计）。

音频服务可在书的文件夹提供 `chapters.json`，章节顺序由清单决定。每章的 `file` 是对应的本地文件名，已在设备上的章节可省略 `url`；提供 URL 时请使用已生成音频的 HTTPS 直链，单文件下载上限 64 MiB。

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

从控制中心、「有声书」、播放页右上角或「纯朗读」进入。打开蓝牙，让耳机或音箱进入配对模式，点「搜索附近设备」，搜索完成后点设备名发起配对；已配对的设备可直接连接或断开。音频输出显示「已就绪」后再开始播放。

不同 Kindle 固件开放的蓝牙接口有差异。如果需要配对码或搜索无结果，可从页面底部确认退出到原厂系统完成配对。网页原型只模拟蓝牙和播放交互。

### 生成有声书与边看边听

1. 点开西红柿书籍，选「听书 → 生成有声书」，再选一章和朗读音色。确认页显示字数、段数和本次需合成的段数，**确认后**才会把未缓存的文字发给 MiMo。生成时可以不连接耳机。仅有书目信息的 XX 读书书籍没有正文，仍可关联本地音频。
2. 在「有声书 → 有声书架」（或详情页「听书 → 有声书架」）按书名、章节或版本查找已保存的内容。选「播放有声书」可直接重听，选「边看边听」可同时看文字。旧缓存中没有书名和原文的音频归入「未归档的朗读片段」，仅支持播放。
3. 在阅读栏点「听 → 边看边听」，可朗读当前页或从本章开头朗读。跟读页按 MiMo 音频段切换原文，带时间字幕的版本按字幕切换，可暂停、跳段，也可切换到普通播放器。跟读页独立显示文字，不修改电子书的翻页进度。

完整音频、对应文字和书目索引保存在 KOReader 数据目录的 `potatoreader-audio/`。离线重听无需密钥。备份或迁移时请保留整个目录，避免公开含有私人阅读内容的文件。不同章节可能共用相同的音频文件。

### MiMo 纯朗读

适合教材、历史和科普读物。使用小米官方接口的 `mimo-v2.5-tts`，按原文顺序用同一音色朗读，不做分角色和音效处理。

1. 打开「有声书 → 纯朗读」，输入小米 MiMo API Key，选择默认、白桦、茉莉、苏打或冰糖。连接蓝牙后可用内置科普短句试听。
2. 在阅读栏点「听 → 朗读本页或本章」，选择当前页或从头朗读本章。其他可重排的书籍可在 KOReader 工具菜单打开「纯朗读 · MiMo」，也可长按选中文字后点「纯朗读」。只有图片、无法选中文字的页面不支持。
3. 核对字数和待生成段数后再确认。每段最多 220 个字符，单次最多 80 段。待生成的文字会发往小米并按用量计费，仅在有权提交原文时使用。全部片段就绪后通过 Audiobook Read-Along 播放。返回或停止会取消余下任务，已发出的请求仍可能计费。

设备需要支持 HTTPS 的 `curl` 和有效的 CA 证书。密钥以明文保存在 KOReader 设置目录的 `potatoreader-mimo.key`，页面可移除密钥；请勿公开设备备份，也不要开放无密码的网络访问。试听和未完成的片段缓存在 `cache/potatoreader-tts/`，同一原文、音色和设置可离线复用，更换音色需要重新合成。清理该目录前请先停止播放；它不影响已归档的有声书。

## 已知限制与待办

- **新功能未经真机验证**：封面缩小约 4% 后两行书名与进度条的对齐、角标位置（依赖 `OverlapGroup` 的 `overlap_align`）、点按 / 长按手感、阅读栏五个按钮的宽度、睡眠定时在息屏期间的触发（Kindle 挂起时 `scheduleIn` 可能延迟到唤醒后）、追更缓存在 Wi-Fi 重连时的触发频率和耗电、夜间反色的刷新效果。
- **详情页「继续阅读」只显示已读章数**，没有章名：数据里没有章名，要拉目录才有。
- **播放条不会自动感知曲目自然播完**：它在开始、暂停、停止、定时关闭和关闭播放页时刷新。
- **筛选条件不跨重启保存**；置顶会保存。
- **XX 读书仅支持导入**，暂不支持在线搜索全站、正文下载和进度回传。
- **尚未实现**：本地电子书作为第三内容源、阅读统计、备份导出、`weread.json` 自动发现。
- 仅在单台设备（Kindle Basic 3）上验证过。

## 开发

没有 Kindle 也可以跑浏览器原型和测试。

```sh
cd app
npm ci
npm run dev
```

运行 Lua 测试需要把 `luajit` 加入 `PATH`，也可以用环境变量 `LUAJIT` 指定可执行文件：

```sh
python3 -m pip install -r tests/requirements-test.txt
python3 tests/run_all.py
```

目录结构：

| 路径 | 内容 |
| --- | --- |
| `03-custom/unified_ui.koplugin/` | PotatoReader 插件本体（`main.lua` 控制器；`unified/` 下是模型、书架、缓存、有声书、蓝牙、MiMo；`unified/ui/` 是界面） |
| `03-custom/deploy_unified.sh` | 部署到已挂载 Kindle 的脚本 |
| `03-custom/patches/` | KOReader 自动启动与息屏图补丁 |
| `01-fanqie-plugin/` | 对西红柿上游插件的四份兼容修改 |
| `app/` | Vite 浏览器原型 |
| `tests/` | Lua 行为测试（`*_spec.lua`）、部署脚本检查和 `run_all.py` |

## 许可证

PotatoReader 以 [GPL-3.0-only](LICENSE) 发布。西红柿适配所用的四份 Lua 文件基于 [hesan1232 的上游插件](https://github.com/hesan1232/fanqie.koplugin)，保留其 GPL-3.0 许可。KOReader 和其他独立依赖各自使用上游许可证。
