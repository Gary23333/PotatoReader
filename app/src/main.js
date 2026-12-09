const icons = {
  headphones: '<path d="M3 16v-4a9 9 0 0 1 18 0v4"/><rect x="3" y="12" width="5" height="8" rx="2"/><rect x="16" y="12" width="5" height="8" rx="2"/>',
  bluetooth: '<path d="M6.5 6.5 17.5 17.5 12 22V2l5.5 4.5-11 11"/>',
  menu: '<path d="M5 7h14M5 12h14M5 17h14"/>',
  refresh: '<path d="M20 11a8 8 0 1 0-2.3 5.7M20 5v6h-6"/>',
  back: '<path d="m15 18-6-6 6-6"/>',
  close: '<path d="m6 6 12 12M18 6 6 18"/>',
  chevronLeft: '<path d="m14 17-5-5 5-5"/>',
  chevronRight: '<path d="m10 17 5-5-5-5"/>',
  search: '<circle cx="11" cy="11" r="7"/><path d="m20 20-4-4"/>',
  sort: '<path d="M8 6h12M8 12h8M8 18h4M4 4v16m0 0-2-2m2 2 2-2"/>',
  source: '<circle cx="12" cy="12" r="8"/><path d="M4 12h16M12 4a13 13 0 0 1 0 16M12 4a13 13 0 0 0 0 16"/>',
  book: '<path d="M4 5.5A2.5 2.5 0 0 1 6.5 3H11v16H6.5A2.5 2.5 0 0 0 4 21.5zM20 5.5A2.5 2.5 0 0 0 17.5 3H13v16h4.5a2.5 2.5 0 0 1 2.5 2.5z"/>',
  store: '<path d="M4 10v10h16V10M3 4h18l-1 6a3 3 0 0 1-4 1 3 3 0 0 1-4 0 3 3 0 0 1-4 0 3 3 0 0 1-4-1zM9 20v-5h6v5"/>',
  pointer: '<path d="M8 12V6a2 2 0 0 1 4 0v5-7a2 2 0 0 1 4 0v7-5a2 2 0 0 1 4 0v9c0 4-3 6-7 6h-1c-3 0-5-2-7-5l-2-3a2 2 0 0 1 3-2l2 2"/>',
  chapters: '<path d="M6 4h12v16H6zM9 8h6M9 12h6M9 16h4"/>',
  clock: '<circle cx="12" cy="12" r="8"/><path d="M12 7v5l3 2"/>',
  wifi: '<path d="M4 9a12 12 0 0 1 16 0M7 13a7 7 0 0 1 10 0M10 17a3 3 0 0 1 4 0"/><circle cx="12" cy="20" r=".5"/>',
  settings: '<path d="M4 7h10M18 7h2M4 17h2M10 17h10"/><circle cx="16" cy="7" r="2"/><circle cx="8" cy="17" r="2"/>',
};
const icon = (name) => `<svg viewBox="0 0 24 24" aria-hidden="true">${icons[name] || icons.book}</svg>`;
const escapeHtml = (value) => String(value).replace(/[&<>'"]/g, (char) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', "'": '&#39;', '"': '&quot;' })[char]);

const books = [
  { id: 'a', title: '十日终焉', author: '杀虫队队员', category: '悬疑', total: 1368, read: 426, cached: 20, recent: 98, added: 8, cover: 'oklch(0.87 0.008 85)' },
  { id: 'b', title: '我不是戏神', author: '三九音域', category: '都市', total: 1250, read: 188, cached: 10, recent: 92, added: 7, cover: 'oklch(0.8 0.008 85)' },
  { id: 'c', title: '夜幕之下', author: '三九音域', category: '都市', total: 1050, read: 1050, cached: 30, recent: 84, added: 6, cover: 'oklch(0.9 0.006 85)' },
  { id: 'd', title: '异兽迷城', author: '彭湃', category: '科幻', total: 980, read: 72, cached: 0, recent: 76, added: 5, cover: 'oklch(0.83 0.006 85)' },
  { id: 'e', title: '北派盗墓笔记', author: '云峰', category: '悬疑', total: 1480, read: 305, cached: 10, recent: 68, added: 4, cover: 'oklch(0.88 0.008 85)' },
  { id: 'f', title: '烟雨楼', author: '惊鸿', category: '玄幻', total: 2150, read: 0, cached: 0, recent: 55, added: 3, cover: 'oklch(0.78 0.008 85)' },
  { id: 'g', title: '传说管理局', author: '杀虫队队员', category: '玄幻', total: 760, read: 122, cached: 20, recent: 45, added: 2, cover: 'oklch(0.86 0.008 85)' },
  { id: 'h', title: '长生', author: '风御九秋', category: '历史', total: 920, read: 18, cached: 0, recent: 32, added: 1, cover: 'oklch(0.91 0.005 85)' },
];
const extraTitles = ['山海行记', '长夜将明', '春日来信', '雾隐山城', '纸上星河', '人间小满', '旧城往事', '风雪归人', '南山笔记', '灯塔之光'];
const extraCovers = ['0.86', '0.82', '0.9', '0.79', '0.88'];
extraTitles.forEach((title, index) => books.push({
  id: `demo-${index + 1}`, title, author: '示例作者', category: categoriesForDemo(index),
  total: 620 + index * 37, read: index % 3 === 0 ? 0 : 12 + index * 5, cached: index % 4 === 0 ? 10 : 0,
  recent: 24 - index, added: 18 + index, cover: `oklch(${extraCovers[index % extraCovers.length]} 0.006 85)`,
}));
function categoriesForDemo(index) {
  return ['玄幻', '都市', '历史', '科幻', '悬疑'][index % 5];
}
const sortLabels = { recent: '最近阅读', added: '加入顺序', title: '书名', progress: '阅读进度', source: '内容源' };
const storeTabs = { featured: '精选', rank: '榜单', category: '分类' };
const categories = ['全部', '玄幻', '都市', '历史', '科幻', '悬疑'];
const readerDefaults = { fontSize: 18, lineHeight: 1.9, margin: 36, turn: 'tap', layout: 'both', brightness: 100, background: 'paper', shortcuts: ['chapters'] };
function loadReaderSettings() {
  try {
    const saved = JSON.parse(localStorage.getItem('kindle-reader-settings') || '{}');
    const brightness = Number(saved.brightness);
    const shortcuts = Array.isArray(saved.shortcuts)
      ? [...new Set(saved.shortcuts.filter((item) => ['chapters', 'cache', 'wifi'].includes(item)))]
      : [...readerDefaults.shortcuts];
    return {
      fontSize: [14, 16, 18, 20, 22, 24, 26].includes(saved.fontSize) ? saved.fontSize : readerDefaults.fontSize,
      lineHeight: [1.6, 1.9, 2.2].includes(saved.lineHeight) ? saved.lineHeight : readerDefaults.lineHeight,
      margin: [20, 36, 52].includes(saved.margin) ? saved.margin : readerDefaults.margin,
      turn: ['tap', 'swipe'].includes(saved.turn) ? saved.turn : readerDefaults.turn,
      layout: ['both', 'top', 'bottom'].includes(saved.layout) ? saved.layout : readerDefaults.layout,
      brightness: brightness >= 20 && brightness <= 100 && brightness % 10 === 0 ? brightness : readerDefaults.brightness,
      background: ['paper', 'white', 'dark'].includes(saved.background) ? saved.background : readerDefaults.background,
      shortcuts,
    };
  } catch {
    return { ...readerDefaults, shortcuts: [...readerDefaults.shortcuts] };
  }
}
const state = {
  visibleCount: 6, sort: 'recent', asc: false, query: '', view: 'library', selectedId: null,
  dialog: null, busy: false, returnView: 'library', storeTab: 'featured', storeCategory: '全部', storeQuery: '',
  readerSettings: loadReaderSettings(), readerControls: true, readerChapter: 1,
};
const app = document.querySelector('#app');
const toast = document.querySelector('#toast');
let toastTimer;
let lastDialog = null;
let focusBeforeDialog = null;

function progress(book) {
  return book.read === 0 ? `未读 · ${book.total} 章` : `${book.read}/${book.total} 章`;
}
function selectedBook() {
  return books.find((book) => book.id === state.selectedId);
}
function filteredBooks() {
  const needle = state.query.trim().toLocaleLowerCase('zh-CN');
  const result = books.filter((book) => !needle || `${book.title} ${book.author} 西红柿`.toLocaleLowerCase('zh-CN').includes(needle));
  const direction = state.asc ? 1 : -1;
  return result.sort((a, b) => {
    let comparison = 0;
    if (state.sort === 'title') comparison = a.title.localeCompare(b.title, 'zh-CN');
    else if (state.sort === 'progress') comparison = (a.read / a.total) - (b.read / b.total);
    else if (state.sort === 'added') comparison = a.added - b.added;
    else if (state.sort === 'source') comparison = 0;
    else comparison = a.recent - b.recent;
    return comparison * direction || a.id.localeCompare(b.id);
  });
}
function storeBooks() {
  const needle = state.storeQuery.trim().toLocaleLowerCase('zh-CN');
  return books.filter((book) => {
    const matchesCategory = state.storeCategory === '全部' || book.category === state.storeCategory;
    const matchesQuery = !needle || `${book.title} ${book.author} ${book.category}`.toLocaleLowerCase('zh-CN').includes(needle);
    return matchesCategory && matchesQuery;
  });
}
function dock() {
  const current = state.view === 'store' ? 'store' : state.libraryMode === 'recent' ? 'recent' : 'library';
  const items = [
    ['dock-store', 'store', 'store', '书城'],
    ['dock-library', 'library', 'book', '书架'],
    ['dock-recent', 'recent', 'clock', '最近'],
    ['audio-home', 'audio', 'headphones', '有声书'],
    ['dock-wifi', 'wifi', 'wifi', state.wifiOn === false ? 'WiFi 关' : 'WiFi'],
  ];
  return `<nav class="bottom-dock" aria-label="快捷导航">${items.map(([action, key, glyph, label]) => `<button class="dock-item ${current === key ? 'is-current' : ''}" data-action="${action}" aria-pressed="${current === key}">${icon(glyph)}<span>${label}</span></button>`).join('')}</nav>`;
}
function header() {
  return `<header class="device-header">
    <button class="icon-button" data-action="menu" aria-label="书架操作">${icon('menu')}</button>
    <div class="device-heading"><h2>PotatoReader</h2><p>西红柿 · ${books.length} 本示例藏书</p></div>
    <button class="icon-button ${state.busy ? 'is-busy' : ''}" data-action="refresh" aria-label="${state.busy ? '正在刷新' : '刷新书架'}" ${state.busy ? 'disabled' : ''}>${icon('refresh')}</button>
  </header>`;
}
function bookCard(book, index, context = 'shelf') {
  const meta = context === 'store' ? `${book.category} · ${book.total} 章` : `${progress(book)}${book.cached ? ` · <span class="cache-mark">缓存 ${book.cached} 章</span>` : ''}`;
  return `<button class="book-card" data-action="book" data-id="${book.id}" aria-label="打开《${escapeHtml(book.title)}》详情">
    <div class="book-cover" style="--cover:${book.cover}">
      <span class="cover-number">${String(index + 1).padStart(2, '0')}</span><span class="cover-rule"></span>
      <span class="cover-title">${escapeHtml(book.title)}</span><span class="cover-author">${escapeHtml(book.author)} · 著</span>
    </div>
    <span class="book-info"><span class="book-title">${escapeHtml(book.title)}</span><span class="book-meta">${meta}</span></span>
  </button>`;
}
function library() {
  const isRecent = state.libraryMode === 'recent';
  const all = isRecent
    ? [...books].sort((a, b) => b.recent - a.recent).slice(0, 6)
    : filteredBooks();
  const visible = isRecent ? all : all.slice(0, state.visibleCount);
  const grid = visible.length
    ? visible.map((book, index) => bookCard(book, index)).join('')
    : `<div class="empty-shelf">${icon('search')}<h3>没有找到这本书</h3><p>试试其他书名、作者或内容源。</p><button class="text-button" data-action="clear-search">清除搜索</button></div>`;
  const loadStatus = visible.length < all.length
    ? `<span id="shelf-sentinel">已加载 ${visible.length} / ${all.length} 本</span><button class="text-button" data-action="load-more">加载更多</button>`
    : `<span>已加载全部 ${all.length} 本</span>`;
  const loadRow = isRecent ? '' : `<div class="shelf-load-row">${loadStatus}</div>`;
  const modeLabel = isRecent ? '最近阅读 · 仅保留 6 本' : '滚动加载 · 每批 6 本';
  const filterLabel = isRecent ? '固定 6 本 · 不滚动' : state.query ? `搜索：${escapeHtml(state.query)}` : `${sortLabels[state.sort]}${state.asc ? ' · 正序' : ' · 倒序'}`;
  return `${header()}
    <div class="library-meta"><span><i class="source-dot"></i>${state.busy ? '正在刷新书架…' : modeLabel}</span><span class="active-filter">${filterLabel}</span></div>
    <main class="library-scroll${isRecent ? ' is-recent' : ''}" aria-label="${isRecent ? '最近阅读的六本书' : '可滚动书籍列表'}"><div class="book-grid">${grid}</div>${loadRow}</main>`;
}
function store() {
  const all = storeBooks();
  let content;
  if (!all.length) {
    content = `<div class="empty-shelf store-empty">${icon('search')}<h3>书城里没有找到</h3><p>换个关键词或分类试试。</p><button class="text-button" data-action="clear-store-search">清除筛选</button></div>`;
  } else if (state.storeTab === 'rank') {
    content = `<div class="rank-list">${all.map((book, index) => `<button class="rank-row" data-action="book" data-id="${book.id}"><span class="rank-number">${String(index + 1).padStart(2, '0')}</span><span class="rank-info"><strong>${escapeHtml(book.title)}</strong><small>${escapeHtml(book.author)} · ${book.category}</small></span><span class="rank-heat">${Math.max(9, 98 - index * 6)} 万<br>热度</span></button>`).join('')}</div>`;
  } else {
    content = `<div class="store-book-grid">${all.map((book, index) => bookCard(book, index, 'store')).join('')}</div>`;
  }
  const categoryBar = state.storeTab === 'category' ? `<div class="category-grid" aria-label="书籍分类">${categories.map((category) => `<button class="category-button ${state.storeCategory === category ? 'is-current' : ''}" data-action="store-category" data-category="${category}">${category}</button>`).join('')}</div>` : '';
  return `<header class="subpage-header store-header"><button class="icon-button" data-action="back-library" aria-label="返回书架">${icon('back')}</button><div class="device-heading"><h2>西红柿书城</h2><p>精选 · 榜单 · 分类</p></div><button class="icon-button" data-action="store-search-open" aria-label="搜索书城">${icon('search')}</button></header>
    <nav class="store-tabs" aria-label="书城栏目">${Object.entries(storeTabs).map(([key, label]) => `<button class="store-tab ${state.storeTab === key ? 'is-current' : ''}" data-action="store-tab" data-tab="${key}" aria-pressed="${state.storeTab === key}">${label}</button>`).join('')}</nav>
    <div class="store-intro"><span>${state.storeTab === 'featured' ? '今日精选' : state.storeTab === 'rank' ? '热门阅读榜' : '按分类浏览'}</span><small>${state.storeQuery ? `搜索：${escapeHtml(state.storeQuery)}` : `${all.length} 本示例书籍`}</small></div>
    ${categoryBar}<main class="store-body">${content}</main>`;
}
function subpageHeader(title) {
  const label = state.returnView === 'store' ? '返回书城' : '返回书架';
  return `<header class="subpage-header"><button class="icon-button" data-action="back-context" aria-label="${label}">${icon('back')}</button><h2>${escapeHtml(title)}</h2><span></span></header>`;
}
function reader() {
  const book = selectedBook();
  const settings = state.readerSettings;
  const chapter = Math.min(book.total, Math.max(1, state.readerChapter));
  const showTop = state.readerControls && ['both', 'top'].includes(settings.layout);
  const showBottom = state.readerControls && ['both', 'bottom'].includes(settings.layout);
  const progressPercent = Math.min(100, Math.max(1, Math.round(chapter / book.total * 100)));
  const turnHint = settings.turn === 'tap' ? '点按两侧翻页 · 点按正文隐藏控制栏' : '左右滑动翻页 · 点按正文隐藏控制栏';
  const shortcutButtons = settings.shortcuts.map((key) => {
    if (key === 'chapters') return `<button data-action="chapters">${icon('chapters')} 目录</button>`;
    if (key === 'cache') return `<button data-action="cache-open">${icon('book')} 缓存</button>`;
    return `<button data-action="dock-wifi">${icon('wifi')} ${state.wifiOn === false ? 'WiFi 关' : 'WiFi'}</button>`;
  }).join('');
  const topBar = showTop ? `<header class="reader-topbar"><button class="icon-button" data-action="back-context" aria-label="返回书架">${icon('back')}</button><div><strong>${escapeHtml(book.title)}</strong><small>西红柿 · 第 ${chapter} 章</small></div><button class="icon-button" data-action="reader-settings" aria-label="阅读控制中心">${icon('settings')}</button></header>` : '';
  const turnZones = settings.turn === 'tap' ? `<button class="turn-zone turn-prev" data-action="reader-prev" aria-label="上一章">${icon('chevronLeft')}</button><button class="turn-zone turn-next" data-action="reader-next" aria-label="下一章">${icon('chevronRight')}</button>` : '';
  const bottomBar = showBottom ? `<footer class="reader-bottom"><div class="reader-progress"><span>第 ${chapter} 章</span><div class="reader-progress-track" aria-label="阅读进度 ${progressPercent}%"><i style="width:${progressPercent}%"></i></div><span>${progressPercent}%</span></div><div class="reader-actions">${shortcutButtons}<button data-action="audio-home">${icon("headphones")} 有声书</button><button data-action="audio-open" data-value="shelf">边看边听</button><button data-action="audio-open" data-value="voice">纯朗读</button><button data-action="reader-settings">${icon('settings')} 控制中心</button></div><p>${turnHint}</p></footer>` : '';
  return `<section class="reader-view reader-theme-${settings.background}" style="--reader-font-size:${settings.fontSize}px;--reader-line-height:${settings.lineHeight};--reader-margin:${settings.margin}px;--reader-dim:${(100 - settings.brightness) / 200}">${topBar}<div class="reader-body"><article class="reader-page" data-action="reader-toggle" tabindex="0" aria-label="阅读正文，点按隐藏或显示控制栏"><div class="reader-kicker">阅读界面原型</div><h3>第 ${chapter} 章　雾中来信</h3><p>天色将明未明，远处的钟声穿过长街，在潮湿的石板路上留下很轻的回响。他合上手中的信，抬头看向雾深处。</p><p>那里似乎有人站了很久。衣角被风掀起，又缓缓落下。没有招呼，也没有解释，仿佛这次重逢早已写在某个无人知晓的约定里。</p><p>他向前走了一步。城市仍在沉睡，而新的故事已经开始了。</p><p class="reader-note">正文为演示内容 · 实际阅读继续调用西红柿插件</p></article>${turnZones}</div>${bottomBar}</section>`;
}
function chapters() {
  const book = selectedBook();
  const names = ['雾中来信', '旧城回响', '无人街角', '雨夜灯火', '遗失的地址', '黎明之前', '远方来客', '故事之外'];
  return `${subpageHeader('章节目录')}<ol class="chapter-list">${names.map((name, index) => `<li><span>${name}</span><small>${index < 3 ? '已缓存' : '未缓存'}</small></li>`).join('')}</ol><footer class="chapter-footer"><button class="primary-button" data-action="read">${icon('book')} 从第一章阅读</button></footer>`;
}
function sheet(title, content, autofocus = 'close-dialog') {
  return `<div class="modal-layer"><button class="sheet-backdrop" data-action="close-dialog" aria-label="关闭对话框"></button><section class="sheet" role="dialog" aria-modal="true" aria-labelledby="dialog-title"><div class="sheet-handle"></div><header class="sheet-header"><h3 id="dialog-title">${title}</h3><button class="icon-button" data-action="close-dialog" aria-label="关闭" ${autofocus === 'close-dialog' ? 'data-autofocus' : ''}>${icon('close')}</button></header>${content}</section></div>`;
}
function menuDialog() {
  const rows = [
    ['refresh', '刷新书架', '重新获取最新书架'],
    ['sort-open', '排序方式', `${sortLabels[state.sort]} · ${state.asc ? '正序' : '倒序'}`],
    ['search-open', '搜索书架', state.query || '书名 / 作者 / 内容源'],
    ['audio-home', '有声书', '播放 / 纯朗读 / 蓝牙连接'],
    ['sources-open', '内容源状态', '西红柿已连接'],
    ['reader-settings', '全局阅读设置', '亮度 / 排版 / 控制中心 · 所有书籍共用'],
    ['store', '西红柿书城', '精选 / 榜单 / 分类'],
  ];
  return sheet('书架操作', `<div class="action-list">${rows.map(([action, label, note]) => `<button class="action-row" data-action="${action}"><span>${label}</span><small>${escapeHtml(note)}</small></button>`).join('')}</div>`);
}
function detailDialog() {
  const book = selectedBook();
  return sheet('书籍详情', `<div class="book-detail-head"><div class="detail-cover">${escapeHtml(book.title)}</div><div><h3>${escapeHtml(book.title)}</h3><p class="detail-author">${escapeHtml(book.author)} · 著</p><p class="detail-progress">${book.category} · ${progress(book)}</p><p class="detail-source">西红柿 · 已缓存 ${book.cached} 章</p></div></div><button class="primary-button" data-action="read">${icon('book')} ${book.read ? '继续阅读' : '开始阅读'}</button><button class="action-row" data-action="audio-open" data-value="generate">生成有声书<small>选章生成 · MiMo</small></button><button class="action-row" data-action="audio-home">听这本书<small>有声书与纯朗读</small></button><div class="secondary-actions"><button class="secondary-button" data-action="cache-open">离线缓存</button><button class="secondary-button" data-action="chapters">章节目录</button></div>`);
}
function cacheDialog() {
  const book = selectedBook();
  const start = Math.min(book.read + 1, book.total);
  return sheet('离线缓存', `<p class="sheet-copy">《${escapeHtml(book.title)}》<br>从第 ${start} 章开始，下载时自动跳过已有缓存。</p><div class="cache-options">${[10, 20, 30].map((count) => `<button class="cache-option" data-action="cache" data-count="${count}"><strong>${count}</strong><span>后续章节</span></button>`).join('')}</div>`);
}
function sortDialog() {
  return sheet('排序方式', `<div class="action-list">${Object.entries(sortLabels).map(([key, label]) => `<button class="action-row ${state.sort === key ? 'is-selected' : ''}" data-action="sort" data-sort="${key}"><span>${label}</span><small>${state.sort === key ? (state.asc ? '再次点按切换为倒序' : '再次点按切换为正序') : '点按选择'}</small></button>`).join('')}</div>`);
}
function searchDialog() {
  return sheet('搜索 PotatoReader', `<form class="search-form" id="search-form"><label for="shelf-search">书名 / 作者 / 内容源，留空清除</label><input class="search-input" id="shelf-search" name="query" value="${escapeHtml(state.query)}" placeholder="例如：十日终焉" data-autofocus><button class="primary-button" type="submit">${icon('search')} 搜索</button></form>`, 'input');
}
function storeSearchDialog() {
  return sheet('搜索西红柿书城', `<form class="search-form" id="store-search-form"><label for="store-search">书名 / 作者 / 分类，留空清除</label><input class="search-input" id="store-search" name="query" value="${escapeHtml(state.storeQuery)}" placeholder="例如：悬疑" data-autofocus><button class="primary-button" type="submit">${icon('search')} 搜索书城</button></form>`, 'input');
}
function sourcesDialog() {
  return sheet('内容源状态', `<div class="source-list"><div class="source-item"><span class="source-icon">西</span><div><strong>西红柿平台</strong><small>${books.length} 本示例藏书 · 支持阅读与缓存</small></div><span class="source-status">已连接</span></div><div class="source-item"><span class="source-icon">XX</span><div><strong>XX 读书</strong><small>在 Kindle 上导入个人书架和书城数据</small></div><span class="source-status">支持导入</span></div></div><p class="sheet-copy" style="margin-top:16px">不同来源使用统一书籍模型展示，界面不依赖具体平台字段。</p>`);
}
function readerSettingsDialog() {
  const settings = state.readerSettings;
  const groups = [
    ['background', '阅读背景', [['paper', '纸白'], ['white', '纯白'], ['dark', '夜读']]],
    ['lineHeight', '行距', [[1.6, '紧凑'], [1.9, '舒适'], [2.2, '宽松']]],
    ['margin', '页边距', [[20, '窄'], [36, '标准'], [52, '宽']]],
    ['turn', '翻页方式', [['tap', '点击两侧'], ['swipe', '左右滑动']]],
    ['layout', '控制栏布局', [['both', '上下栏'], ['top', '仅顶部'], ['bottom', '仅底部']]],
  ];
  const controls = groups.map(([key, label, options]) => `<div class="reader-setting"><span class="reader-setting-label">${label}</span><div class="setting-segments">${options.map(([value, text]) => `<button class="${String(settings[key]) === String(value) ? 'is-current' : ''}" data-action="reader-setting" data-key="${key}" data-value="${value}" aria-pressed="${String(settings[key]) === String(value)}">${text}</button>`).join('')}</div></div>`).join('');
  const shortcuts = [['chapters', '目录'], ['cache', '离线缓存'], ['wifi', 'WiFi']].map(([value, label]) => `<button class="${settings.shortcuts.includes(value) ? 'is-current' : ''}" data-action="reader-shortcut" data-value="${value}" aria-pressed="${settings.shortcuts.includes(value)}">${label}</button>`).join('');
  const brightness = `<div class="reader-setting"><label class="reader-setting-label" for="reader-brightness">亮度 <output id="reader-brightness-value" for="reader-brightness">${settings.brightness}%</output></label><input class="brightness-slider" id="reader-brightness" data-reader-brightness type="range" min="20" max="100" step="10" value="${settings.brightness}"><div class="brightness-labels"><span>暗</span><span>原型模拟 · 真机接入系统前光</span><span>亮</span></div></div>`;
  const fontSize = `<div class="reader-setting"><span class="reader-setting-label">字号</span><div class="font-stepper"><button data-action="reader-font" data-delta="-2" aria-label="减小字号" ${settings.fontSize <= 14 ? 'disabled' : ''}>−</button><output id="reader-font-value">${settings.fontSize} px</output><button data-action="reader-font" data-delta="2" aria-label="增大字号" ${settings.fontSize >= 26 ? 'disabled' : ''}>＋</button></div></div>`;
  const isReader = state.view === 'reader';
  const title = isReader ? '阅读控制中心' : '全局阅读设置';
  const scope = `<p class="settings-scope">${icon('settings')}<span>唯一全局配置 · 所有书籍共用，不提供单本书覆盖。</span></p>`;
  const closingNote = isReader ? '调整即时生效并保存在当前浏览器。点按正文可隐藏或唤出控制栏。' : '调整会自动保存，并同步应用到所有书籍的阅读控制中心。';
  return sheet(title, `${scope}${brightness}${fontSize}${controls}<div class="reader-setting"><span class="reader-setting-label">控制中心快捷按钮</span><div class="setting-segments">${shortcuts}</div><p class="shortcut-note">再次点按可移除；控制中心入口始终保留。</p></div><button class="secondary-button reader-reset" data-action="reader-reset">恢复默认设置</button><p class="reader-settings-note">${closingNote}</p>`);
}
// The prototype simulates hardware. Local speech is only included in the private offline bundle.
const audio = { screen: 'home', history: [], position: 84, duration: 527, index: 0, playing: false,
  rate: 1, volume: 75, preload: 0, voice: '默认', power: true, output: '旅行耳机', found: false,
  paired: ['旅行耳机'], titles: ['雾中来信', '旧城回响', '无人街角', '雨夜灯火'], book: '山海行记' };
const audioTime = seconds => `${String(Math.floor(seconds / 60)).padStart(2,'0')}:${String(Math.floor(seconds % 60)).padStart(2,'0')}`;
// Optional, privately packaged speech samples. No cloud requests or keys in the demo.
const editions = window.potatoSamples || [];
const narration = new Audio();
let sampleEdition, sampleIndex = 0;
function loadScene(index, play = true) {
  sampleIndex = index;
  const scene = sampleEdition.tracks[index];
  narration.src = scene.src;
  narration.volume = audio.volume/100;
  if (play) narration.play().catch(error => { if (error.name!=='AbortError') showToast('请点继续播放'); });
}
function syncSpeech() {
  const panel=app.querySelector('.follow-text');
  if (!panel || !sampleEdition) return;
  const scene=sampleEdition.tracks[sampleIndex];
  const t=narration.currentTime;
  const cue=Math.max(0,scene.cues.findLastIndex(c=>c.start<=t));
  if (panel.dataset.cue!==String(cue)) {
    panel.dataset.cue=String(cue);
    panel.querySelectorAll('.cue').forEach((line,i)=>line.classList.toggle('speaking',i===cue));
    const line=panel.querySelector('.speaking');
    panel.scrollTop=Math.max(0,line.offsetTop-panel.clientHeight/3);
  }
  const timer=app.querySelector('[data-speech-time]');
  timer.textContent=audioTime(t);
  app.querySelector('[data-speech-seek]').value=t;
  app.querySelector('[data-action="speech-toggle"]').textContent=narration.paused?'继续播放':'暂停';
}
for (const name of ['timeupdate','play','pause','seeked']) narration.addEventListener(name,syncSpeech);
narration.addEventListener('ended',()=>{
  if (!sampleEdition || audio.screen!=='follow' || state.dialog!=='audio') return;
  if (sampleIndex+1<sampleEdition.tracks.length) {
    loadScene(sampleIndex+1);render({preserveScroll:true});syncSpeech();
  } else syncSpeech();
});
function followPanel() {
  if (!sampleEdition) return '';
  const scene=sampleEdition.tracks[sampleIndex];
  return `<div class="follow-screen"><div class="follow-heading"><small>${escapeHtml(sampleEdition.label)}　·　${sampleIndex+1} / ${sampleEdition.tracks.length}</small><h3>${escapeHtml(scene.name)}</h3></div>
    <div class="follow-text">${scene.cues.map((cue,i)=>`<button class="cue" data-action="speech-line" data-value="${i}">${escapeHtml(cue.text)}</button>`).join('')}</div>
    <div class="audio-time"><span data-speech-time>00:00</span><input type="range" min="0" max="${scene.duration}" step="0.1" data-speech-seek value="0" aria-label="跟读进度"><span>${audioTime(scene.duration)}</span></div>
    <div class="audio-buttons"><button class="secondary-button" data-action="speech-prev" ${!sampleIndex?'disabled':''}>上一段</button><button class="primary-button" data-action="speech-toggle">继续播放</button><button class="secondary-button" data-action="speech-next" ${sampleIndex===sampleEdition.tracks.length-1?'disabled':''}>下一段</button></div></div>`;
}
function speechAction(action,control) {
  if (action==='speech-edition') {
    sampleEdition=editions[Number(control.dataset.value)];
    audio.playing=false; audio.history.push(audio.screen); audio.screen='follow';
    loadScene(0);
  } else if (action==='speech-line') {
    narration.currentTime=sampleEdition.tracks[sampleIndex].cues[Number(control.dataset.value)].start;
    if (narration.paused) narration.play();
  } else if (action==='speech-toggle') {
    if (narration.paused) narration.play(); else narration.pause();
  } else loadScene(sampleIndex+(action==='speech-next'?1:-1));
  if (!['speech-line','speech-toggle'].includes(action)) render({preserveScroll:true});
  syncSpeech();
}
app.addEventListener('input',e=>{
  if (e.target.matches('[data-speech-seek]')) narration.currentTime=Number(e.target.value);
});


function audioPanel() {
  const a = audio;
  const row = (id, title, note = '', hint = '›', value = '') => `<button class="audio-row" data-action="audio-${id}" data-value="${escapeHtml(value)}"><span>${escapeHtml(title)}${note ? `<small>${escapeHtml(note)}</small>` : ''}</span><b>${escapeHtml(hint)}</b></button>`;
  const button = (id, label, value = '', primary = false, disabled = false) => `<button class="${primary ? 'primary-button' : 'secondary-button'}" data-action="audio-${id}" data-value="${value}" ${disabled?'disabled':''}>${label}</button>`;
  const group = (...items) => `<div class="audio-buttons">${items.join('')}</div>`;
  const open = (id, label, note, hint) => row('open',label,note,hint,id);
  const current = a.titles[a.index];
  const bluetooth = open('bluetooth','蓝牙连接',a.output || (a.power ? '未连接耳机或音箱' : '蓝牙已关闭'),a.output ? '已就绪' : '管理');
  const frames = {
    shelf: ['有声书架',editions.length ? '已保存在本机 · 点按开始边看边听' : '已生成的章节',()=> editions.length ?
      editions.map((e,i)=>`<button class="edition" data-action="speech-edition" data-value="${i}"><span class="audio-symbol">${icon('headphones')}</span><span><small>${escapeHtml(e.title)}</small><strong>${escapeHtml(e.label)}</strong><small>${e.tracks.length} 段 · ${audioTime(e.tracks.reduce((n,t)=>n+t.duration,0))} · 带字幕</small></span>${icon('chevronRight')}</button>`).join('') :
      '<p class="sheet-copy">暂无本地音频。可从书籍详情进入「生成有声书」。</p>'],
    follow: ['边看边听',sampleEdition?.title || '',followPanel],
    generate: ['生成有声书',selectedBook()?.title || '选择章节',()=> ['雾中来信','旧城回响','无人街角'].map((name,i)=>open('confirm','第 '+(i+1)+' 章 · '+name,'选择章节后核对用量','选择')).join('')],
    confirm: ['生成有声书',a.chapterLabel || 'MiMo · 原文直读',()=>open('voices','朗读音色','MiMo · 原文直读',a.voice)+row('explain','确认生成并保存','用量示例 · 1,560 字，需生成 8 段。预览不扣费。','说明')+open('shelf','查看有声书架','已生成的音频可离线收听')],

    home: ['有声书',a.book,() => `<div class="audio-lead"><div class="audio-symbol">${icon('headphones')}</div><div><small>${a.playing?'正在播放':'继续收听'} · 第 ${a.index+1} 章</small><h3>${current}</h3><span data-audio-time>${audioTime(a.position)}</span> / ${audioTime(a.duration)}</div>${button('open','播放器','player',true)}</div>`
      +open('shelf','有声书架','已生成的章节与朗读片段','打开')+open('queue','本书音频目录','本地文件夹 · 4 章','查看')+open('files','播放音频文件','点按文件即可播放')
      +open('preload','有声书预加载','',a.preload ? `后续 ${a.preload} 章` : '关闭')
      +open('voice','纯朗读','原文直读 · 音色与密钥','MiMo TTS')+bluetooth],
    player: ['听书',a.playing?'正在播放':'已暂停',() => `<div class="audio-title"><small>${escapeHtml(a.book)} · ${a.index+1} / ${a.titles.length}</small><h3>${current}</h3></div>
      <div class="audio-time"><span data-audio-time>${audioTime(a.position)}</span><input type="range" data-audio-seek aria-label="播放位置" min="0" max="${a.duration}" value="${a.position}"><span>${audioTime(a.duration)}</span></div>`
      +group(button('step','上一段',-1,false,!a.index),button('toggle',a.playing?'暂停':'继续播放','',true),button('step','下一段',1,false,a.index===a.titles.length-1))
      +group(button('skip','退 15 秒',-15),button('open','播放列表','queue'),button('skip','进 15 秒',15))
      +group(button('rate','慢一点',-.25),button('rate',a.rate+'×',0),button('rate','快一点',.25))
      +group(button('volume','音量 −',-5),`<span>${a.volume}%</span>`,button('volume','音量 ＋',5))
      +bluetooth+row('stop','停止播放','返回后可保持播放','停止')],
    queue: ['播放列表',a.book,() => a.titles.map((name,i)=>row('track',name,`第 ${i+1} 章`,i===a.index?'当前':'播放',i)).join('')],
    files: ['选择音频','本地示例文件夹',()=>a.titles.map((name,i)=>row('track',`0${i+1}  ${name}.mp3`,'','播放',i)).join('')],
    preload: ['有声书预加载','只下载已有音频',()=>[0,1,3].map(n=>row('preload',n?`接下来 ${n} 章`:'关闭','',a.preload===n?'已选':'选择',n)).join('')],
    voice: ['纯朗读','MiMo TTS · 单人原文直读',()=>open('voices','朗读音色','同一音色贯穿全文',a.voice)
      +row('key','小米 MiMo API Key','仅在 Kindle 上配置，原型不接收密钥','说明')+row('sample','试听科普短句','演示播放操作，不提交云端请求','预览')+bluetooth],
    voices: ['朗读音色','MiMo TTS',()=>['默认','白桦','茉莉','苏打','冰糖'].map(v=>row('voice',v,'',v===a.voice?'已选':'选择',v)).join('')],
    bluetooth: ['蓝牙连接','耳机与音箱',()=>row('power','蓝牙',a.power?'已开启':'已关闭',a.power?'关闭':'开启')
      +(a.power ? `<div class="route-note">${icon('bluetooth')}<span>蓝牙音频输出</span><b>${a.output?'已就绪':'未就绪'}</b></div>`
        +row('scan','搜索附近设备','请将耳机或音箱置于配对模式',a.found?'重新搜索':'搜索')
        +[...a.paired,...(a.found&&!a.paired.includes('客厅音箱')?['客厅音箱']:[])].map(name=>row('pair',name,a.output===name?'已连接':a.paired.includes(name)?'已配对':'附近设备',a.output===name?'断开':a.paired.includes(name)?'连接':'配对',name)).join(''):'')
      +row('stock','前往原厂蓝牙设置','需要输入配对码或无法连接时使用')],
  };
  const [title, note, body] = frames[a.screen];
  return `<section class="audio-panel"><header class="device-header"><button class="icon-button" aria-label="返回" data-action="audio-back">${icon('back')}</button><div class="device-heading"><h2>${title}</h2><p>${escapeHtml(note)}</p></div><button class="icon-button" data-action="close-dialog" aria-label="关闭">${icon('close')}</button></header><div class="audio-body">${body()}</div><p class="audio-caption">${a.screen==="follow"?"点按文字跳转 · 音频来自已生成的本机试听":a.screen==="shelf"&&editions.length?"本地试听 · 不调用云端服务":"操作演示 · 不控制真实设备"}</p></section>`;
}
function audioAction(action, control) {
  const a=audio, value=control.dataset.value, n=Number(value);
  const next = name => { a.history.push(a.screen); a.screen=name; };
  const back = () => { a.screen=a.history.pop() || 'home'; };
  if (action==='audio-explain') showToast('请在 Kindle 上确认生成，网页预览不会扣费');
  if (action==='audio-home') {
    if (['detail','reader'].includes(state.dialog) || state.view==='reader') a.book=selectedBook()?.title || a.book;
    a.screen='home'; a.history=[]; openDialog('audio'); return;
  }
  if (state.dialog!=='audio') { a.history=[]; a.screen='home'; state.dialog='audio'; }
  if (action==='audio-back') { if (!a.history.length) return closeDialog(); back(); }
  if (action==='audio-open') {
    if (value==='confirm') a.chapterLabel=control.querySelector('span').firstChild.textContent;
    next(value);
  }
  if (action==='audio-toggle') { if (!a.output) next('bluetooth'); else a.playing=!a.playing; }
  if (action==='audio-rate') a.rate=n ? Math.max(.75,Math.min(2,a.rate+n)) : 1;
  if (action==='audio-volume') a.volume=Math.max(0,Math.min(100,a.volume+n));
  if (action==='audio-step') { a.index+=n; a.position=0; }
  if (action==='audio-skip') a.position=Math.max(0,Math.min(a.duration,a.position+n));
  if (action==='audio-stop') { a.playing=false; a.screen='home'; a.history=[]; }
  if (action==='audio-track' || action==='audio-sample') {
    if (action==='audio-track') a.index=n;
    if (action==='audio-sample') {
      a.beforeSample={book:a.book, titles:a.titles, index:a.index, position:a.position, duration:a.duration};
      a.book='MiMo · 科普短句'; a.titles=['水的沸点']; a.index=0; a.duration=12;
    }
    a.position=0; a.playing=!!a.output; a.history=['home']; a.screen='player';
    if (!a.output) next('bluetooth');
  }
  if (action==='audio-voice') { a.voice=value; back(); }
  if (action==='audio-preload') { a.preload=n; back(); }
  if (action==='audio-key') showToast('请在 Kindle 的纯朗读页面配置密钥');
  if (action==='audio-stock') showToast('真机会先询问是否退出到原厂系统');
  if (action==='audio-power') { a.power=!a.power; a.output=''; a.found=false; a.playing=false; }
  if (action==='audio-scan') { a.found=true; showToast('附近设备列表已更新'); }
  if (action==='audio-pair') { if (!a.paired.includes(value)) a.paired.push(value); a.output=a.output===value?'':value; if (!a.output) a.playing=false; }
  if (a.screen==='home' && a.beforeSample) { Object.assign(a,a.beforeSample); a.playing=false; delete a.beforeSample; }
  render({preserveScroll:true});
}
app.addEventListener('input', e=>{
  if (e.target.matches('[data-audio-seek]')) {
    audio.position=Number(e.target.value);
    app.querySelector('[data-audio-time]').textContent=audioTime(audio.position);
  }
});
setInterval(()=>{
  if (!audio.playing) return;
  audio.position=Math.min(audio.duration,audio.position+audio.rate);
  if (audio.position===audio.duration) {
    audio.playing=false;
    if (state.dialog==='audio' && audio.screen!=='follow') render({preserveScroll:true});
  }
  const time=app.querySelector('[data-audio-time]'), slider=app.querySelector('[data-audio-seek]');
  if (time) time.textContent=audioTime(audio.position);
  if (slider && document.activeElement!==slider) slider.value=audio.position;
},1000);


function dialog() {
  if (state.dialog === 'audio') return audioPanel();
  if (state.dialog === 'menu') return menuDialog();
  if (state.dialog === 'detail') return detailDialog();
  if (state.dialog === 'cache') return cacheDialog();
  if (state.dialog === 'sort') return sortDialog();
  if (state.dialog === 'search') return searchDialog();
  if (state.dialog === 'store-search') return storeSearchDialog();
  if (state.dialog === 'sources') return sourcesDialog();
  if (state.dialog === 'reader-settings') return readerSettingsDialog();
  return '';
}
let shelfObserver;
function loadMoreBooks() {
  const total = filteredBooks().length;
  if (state.visibleCount >= total) return;
  state.visibleCount = Math.min(total, state.visibleCount + 6);
  render({ preserveScroll: true });
}
function setupShelfObserver() {
  shelfObserver?.disconnect();
  if (state.view !== 'library') return;
  const root = app.querySelector('.library-scroll');
  const sentinel = app.querySelector('#shelf-sentinel');
  if (!root || !sentinel) return;
  shelfObserver = new IntersectionObserver((entries) => {
    if (entries.some((entry) => entry.isIntersecting)) loadMoreBooks();
  }, { root, rootMargin: '0px' });
  shelfObserver.observe(sentinel);
}
function saveReaderSettings() {
  try { localStorage.setItem('kindle-reader-settings', JSON.stringify(state.readerSettings)); } catch { /* 原型在存储不可用时仍保持当前设置。 */ }
}
function turnReaderPage(delta) {
  if (state.view !== 'reader') return;
  const book = selectedBook();
  const nextChapter = Math.min(book.total, Math.max(1, state.readerChapter + delta));
  if (nextChapter === state.readerChapter) {
    showToast(delta < 0 ? '已经是第一章' : '已经是最后一章');
    return;
  }
  state.readerChapter = nextChapter;
  state.readerControls = true;
  render();
}
function render(options = {}) {
  if (state.dialog!=='audio' || audio.screen!=='follow') narration.pause();
  const previousScroll = options.preserveScroll ? app.querySelector('.library-scroll')?.scrollTop || 0 : 0;
  const previousReaderScroll = options.preserveScroll ? app.querySelector('.reader-page')?.scrollTop || 0 : 0;
  const previousSheetScroll = options.preserveScroll ? app.querySelector('.sheet')?.scrollTop || 0 : 0;
  const page = state.view === 'reader' ? reader() : state.view === 'chapters' ? chapters() : state.view === 'store' ? store() : library();
  const navigation = ['library', 'store'].includes(state.view) ? dock() : '';
  app.innerHTML = `<div class="prototype-shell"><aside class="prototype-notes"><span class="prototype-label">本地交互原型</span><h1>一只书架，<br>连接不同故事。</h1><p>为 Kindle 电纸屏设计的统一内容入口。当前展示西红柿示例数据，Kindle 版支持导入 XX 读书数据。</p><dl class="prototype-specs"><div><dt>屏幕比例</dt><dd>1072 × 1448</dd></div><div><dt>书架布局</dt><dd>3 列 × 滚动加载</dd></div><div><dt>加载策略</dt><dd>首批 6 本 · 每批 6 本</dd></div><div><dt>缓存档位</dt><dd>10 / 20 / 30 章</dd></div></dl><p class="prototype-hint">${icon('pointer')}<span>上下滚动书架，接近底部自动加载；也可点「加载更多」。所有数据均为演示。</span></p></aside><div class="device-stage"><div class="device"><div class="device-screen">${page}${navigation}${dialog()}</div></div></div></div>`;
  const scroller = app.querySelector('.library-scroll');
  if (scroller) scroller.scrollTop = previousScroll;
  const readerScroller = app.querySelector('.reader-page');
  if (readerScroller) readerScroller.scrollTop = previousReaderScroll;
  const sheetScroller = app.querySelector('.sheet');
  if (sheetScroller) sheetScroller.scrollTop = previousSheetScroll;
  setupShelfObserver();
  if (state.dialog !== lastDialog) {
    if (state.dialog) {
      focusBeforeDialog = document.activeElement;
      requestAnimationFrame(() => app.querySelector('[data-autofocus]')?.focus());
    } else if (lastDialog && focusBeforeDialog?.isConnected) {
      focusBeforeDialog.focus();
    }
    lastDialog = state.dialog;
  }
}
function showToast(message) {
  clearTimeout(toastTimer);
  toast.textContent = message;
  toast.classList.add('is-visible');
  toastTimer = setTimeout(() => toast.classList.remove('is-visible'), 2400);
}
function openDialog(name) {
  state.dialog = name;
  render({ preserveScroll: true });
}
function closeDialog() {
  state.dialog = null;
  render({ preserveScroll: true });
}
function refreshShelf() {
  if (state.busy) return;
  state.dialog = null;
  state.busy = true;
  render();
  setTimeout(() => {
    state.busy = false;
    render();
    showToast('书架已刷新 · 示例数据保持不变');
  }, 650);
}

app.addEventListener('click', (event) => {
  const control = event.target.closest('[data-action]');
  if (!control || control.disabled) return;
  const action = control.dataset.action;
  if (action.startsWith('speech-')) return speechAction(action,control);
  if (action.startsWith('audio-')) return audioAction(action,control);
  if (action === 'menu') openDialog('menu');
  else if (action === 'close-dialog') closeDialog();
  else if (action === 'refresh') refreshShelf();
  else if (action === 'book') { state.selectedId = control.dataset.id; state.returnView = state.view; openDialog('detail'); }
  else if (action === 'load-more') loadMoreBooks();
  else if (action === 'sort-open') openDialog('sort');
  else if (action === 'search-open') openDialog('search');
  else if (action === 'store-search-open') openDialog('store-search');
  else if (action === 'sources-open') openDialog('sources');
  else if (action === 'cache-open') openDialog('cache');
  else if (action === 'reader-settings') openDialog('reader-settings');
  else if (action === 'reader-toggle') { state.readerControls = !state.readerControls; render({ preserveScroll: true }); }
  else if (action === 'reader-prev') turnReaderPage(-1);
  else if (action === 'reader-next') turnReaderPage(1);
  else if (action === 'reader-font') {
    state.readerSettings.fontSize = Math.min(26, Math.max(14, state.readerSettings.fontSize + Number(control.dataset.delta)));
    saveReaderSettings(); render({ preserveScroll: true });
  }
  else if (action === 'reader-setting') {
    const key = control.dataset.key;
    if (!['lineHeight', 'margin', 'turn', 'layout', 'background'].includes(key)) return;
    state.readerSettings[key] = ['lineHeight', 'margin'].includes(key) ? Number(control.dataset.value) : control.dataset.value;
    saveReaderSettings(); render({ preserveScroll: true });
  }
  else if (action === 'reader-shortcut') {
    const key = control.dataset.value;
    if (!['chapters', 'cache', 'wifi'].includes(key)) return;
    state.readerSettings.shortcuts = state.readerSettings.shortcuts.includes(key)
      ? state.readerSettings.shortcuts.filter((item) => item !== key)
      : [...state.readerSettings.shortcuts, key];
    saveReaderSettings(); render({ preserveScroll: true });
  }
  else if (action === 'reader-reset') {
    state.readerSettings = { ...readerDefaults, shortcuts: [...readerDefaults.shortcuts] };
    saveReaderSettings(); render({ preserveScroll: true }); showToast('已恢复默认阅读设置');
  }
  else if (action === 'dock-store') { state.view = 'store'; state.dialog = null; render(); }
  else if (action === 'dock-library') { state.view = 'library'; state.libraryMode = 'shelf'; state.dialog = null; render(); }
  else if (action === 'dock-recent') {
    state.view = 'library'; state.libraryMode = 'recent'; state.sort = 'recent'; state.asc = false; state.visibleCount = 6; state.query = ''; state.dialog = null;
    render(); showToast('仅显示最近阅读的 6 本');
  }
  else if (action === 'dock-wifi') {
    state.wifiOn = state.wifiOn === false;
    render(); showToast(state.wifiOn ? 'WiFi 已开启 · 原型状态' : 'WiFi 已关闭 · 原型状态');
  }
  else if (action === 'store') { state.dialog = null; state.view = 'store'; render(); }
  else if (action === 'store-tab') { state.storeTab = control.dataset.tab; state.storeCategory = '全部'; render(); }
  else if (action === 'store-category') { state.storeCategory = control.dataset.category; render(); }
  else if (action === 'clear-search') { state.query = ''; state.visibleCount = 6; render(); }
  else if (action === 'clear-store-search') { state.storeQuery = ''; state.storeCategory = '全部'; render(); }
  else if (action === 'sort') {
    const key = control.dataset.sort;
    if (state.sort === key) state.asc = !state.asc;
    else { state.sort = key; state.asc = ['title', 'source', 'added'].includes(key); }
    state.visibleCount = 6;
    closeDialog();
  } else if (action === 'cache') {
    const book = selectedBook();
    const count = Number(control.dataset.count);
    book.cached = Math.min(book.total, book.cached + count);
    closeDialog();
    showToast(`已加入缓存任务：后续 ${count} 章`);
  } else if (action === 'read') {
    state.readerChapter = state.view === 'chapters' ? 1 : Math.max(1, selectedBook().read);
    state.readerControls = true; state.dialog = null; state.view = 'reader'; render();
  }
  else if (action === 'chapters') { state.dialog = null; state.view = 'chapters'; render(); }
  else if (action === 'back-context') { state.view = state.returnView; render(); }
  else if (action === 'back-library') { state.view = 'library'; render(); }
});
let readerTouchStart = null;
app.addEventListener('touchstart', (event) => {
  if (state.view !== 'reader' || state.dialog || state.readerSettings.turn !== 'swipe' || !event.target.closest('.reader-page')) return;
  const touch = event.touches[0];
  readerTouchStart = { x: touch.clientX, y: touch.clientY };
}, { passive: true });
app.addEventListener('touchend', (event) => {
  if (!readerTouchStart) return;
  const touch = event.changedTouches[0];
  const deltaX = touch.clientX - readerTouchStart.x;
  const deltaY = touch.clientY - readerTouchStart.y;
  readerTouchStart = null;
  if (Math.abs(deltaX) >= 50 && Math.abs(deltaX) > Math.abs(deltaY) * 1.25) turnReaderPage(deltaX < 0 ? 1 : -1);
}, { passive: true });
app.addEventListener('input', (event) => {
  if (!event.target.matches('[data-reader-brightness]')) return;
  const brightness = Math.min(100, Math.max(20, Math.round(Number(event.target.value) / 10) * 10));
  state.readerSettings.brightness = brightness;
  app.querySelector('.reader-view')?.style.setProperty('--reader-dim', String((100 - brightness) / 200));
  const output = app.querySelector('#reader-brightness-value');
  if (output) output.textContent = `${brightness}%`;
  saveReaderSettings();
});
app.addEventListener('submit', (event) => {
  if (!['search-form', 'store-search-form'].includes(event.target.id)) return;
  event.preventDefault();
  const query = new FormData(event.target).get('query').trim();
  if (event.target.id === 'store-search-form') {
    state.storeQuery = query;
    state.storeCategory = '全部';
  } else {
    state.query = query;
    state.visibleCount = 6;
  }
  closeDialog();
  showToast(query ? `正在筛选：${query}` : '已清除搜索');
});
document.addEventListener('keydown', (event) => {
  if (!state.dialog && state.view === 'reader' && event.target.dataset.action === 'reader-toggle' && ['Enter', ' '].includes(event.key)) {
    event.preventDefault(); state.readerControls = !state.readerControls; render({ preserveScroll: true }); return;
  }
  if (!state.dialog) return;
  if (event.key === 'Escape') { event.preventDefault(); closeDialog(); return; }
  if (event.key !== 'Tab') return;
  const focusable = [...app.querySelectorAll('.sheet button:not(:disabled), .sheet input, .sheet [tabindex="0"]')];
  if (!focusable.length) return;
  const first = focusable[0];
  const last = focusable[focusable.length - 1];
  if (event.shiftKey && document.activeElement === first) { event.preventDefault(); last.focus(); }
  else if (!event.shiftKey && document.activeElement === last) { event.preventDefault(); first.focus(); }
});

if (editions.length) {
  state.dialog='audio';
  audio.screen='shelf';
  audio.history=['home'];
}
render();
