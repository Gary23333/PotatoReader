-- 「PotatoReader」插件：控制器只依赖统一模型、注册表与内容源能力。
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local NetworkMgr = require("ui/network/manager")
local logger = require("logger")
local _ = require("gettext")

local Registry = require("unified.registry")
local Library = require("unified.library")
local CacheService = require("unified.cache_service")
local Models = require("unified.models")
local Errors = require("unified.errors")
local FanqieSource = require("unified.sources.fanqie")
local WeReadSource = require("unified.sources.weread")

local UnifiedUI = WidgetContainer:new{
    name = "unified_ui",
}

local WELCOME_SKIPPED = "potatoreader_welcome_skipped"
local WELCOME_ACTIVE = "potatoreader_welcome_active"

local function welcomeAuthorizationKey(source)
    return "potatoreader_welcome_authorization_" .. source.id
end

local SORTS = {
    { key = "recent", label = "最近阅读" },
    { key = "added", label = "加入顺序" },
    { key = "title", label = "书名" },
    { key = "progress", label = "阅读进度" },
    { key = "source", label = "内容源" },
}

function UnifiedUI:_setup()
    if self.registry then return end
    self.registry = Registry.new()
    self.library = Library.new(self.registry, { async = self.async })
    self.cache_service = CacheService.new(self.registry)
    self.sort_key = "recent"
    self.sort_asc = false
    self.filter_text = ""
    self.state_filter = "all"
    self.mode = "shelf"
    local ok, source_or_err = pcall(function()
        local source = FanqieSource.new(function() return self:_findFanqie() end)
        assert(self.registry:register(source))
    end)
    if not ok then logger.warn("[unified_ui] source setup failed: ", tostring(source_or_err)) end
    local added, err = pcall(function() assert(self.registry:register(WeReadSource.new())) end)
    if not added then logger.warn("[unified_ui] source setup failed: ", tostring(err)) end
end

function UnifiedUI:init()
    self:_setup()
    self:onDispatcherRegisterActions()
    if self.ui and self.ui.menu then
        self.ui.menu:registerToMainMenu(self)
    end
    if self.ui and self.ui.document then
        local highlight = self.ui.highlight
        if highlight and highlight.addToHighlightDialog then
            highlight:addToHighlightDialog("95_potato_plain_tts", function(owner)
                return { text = "纯朗读", callback = function()
                    local text = owner.selected_text and owner.selected_text.text
                    owner:onClose()
                    if text then self:showPlainTTS(text) end
                end }
            end)
        end
        local ok, chrome = pcall(function()
            local source = self.registry:get("fanqie")
            local session = source and source:getReadingSession()
            if session then return require("unified.ui.reader").attach(self.ui, self, session) end
        end)
        if ok then self.reader = chrome else logger.warn("[unified_ui] reader setup failed:", tostring(chrome)) end
    end
end

function UnifiedUI:_target()
    if self.ui then return self.ui end
    return UIManager:getTopmostVisibleWidget()
end

--- 判定一个对象是不是西红柿插件实例。
--- 🔴 不能用 name == "fanqie"：FileManager:registerModule 会把插件改名成
---    "filemanager" .. name（即 "filemanagerfanqie"），ReaderUI 侧行为也可能不同。
---    get_shelf 是西红柿适配层的入口，其他插件可能也提供 showBookshelf。
local function isFanqiePlugin(obj)
    if type(obj) ~= "table" then return false end
    if type(obj.get_shelf) == "function" then return true end
    local n = obj.name
    return n == "fanqie" or n == "filemanagerfanqie"
end

function UnifiedUI:_findFanqie(ui)
    ui = ui or self:_target()
    if not ui then return nil end

    -- ① 命名字段（registerModule 会存 self[name]，这是最可靠的）
    local ok1, p1 = pcall(function() return ui.fanqie end)
    if ok1 and isFanqiePlugin(p1) then return p1 end

    -- ② WidgetContainer 数组子控件
    local ok2, p2 = pcall(function()
        for i = 1, #ui do
            if isFanqiePlugin(ui[i]) then return ui[i] end
        end
        return nil
    end)
    if ok2 and p2 then return p2 end

    -- ③ 嵌套一层
    local ok3, p3 = pcall(function() return ui.ui and ui.ui.fanqie end)
    if ok3 and isFanqiePlugin(p3) then return p3 end

    return nil
end

function UnifiedUI:_showInfo(text, timeout)
    UIManager:show(InfoMessage:new{ text = tostring(text), timeout = timeout or 3 })
end

function UnifiedUI:_closeDialog(field)
    local dialog = self[field]
    self[field] = nil
    if dialog then UIManager:close(dialog) end
end

function UnifiedUI:close()
    self:closePlainTTS()
    for _, field in ipairs({ "_welcome", "_listen", "_filter_dialog", "_intro", "_reader_settings", "_download_jobs", "_cache", "_chapters", "_detail",
            "_bluetooth", "_audio_queue", "_sleep_timer", "_audio_player", "_audio_browser", "_audio_resume",
            "_edition", "_generated_chapters", "_generated", "_generate_book",
            "_audiobook_settings", "_audiobook_chapters", "_audiobooks" }) do
        self:_closeDialog(field)
    end
    if self.store then self.store:close() end
    self:_closeDialog("_dialog")
    self:_closeDialog("_sort_dialog")
    self:_closeDialog("_search_dialog")
    local view = self.view
    self.view = nil
    if view then UIManager:close(view) end
end

function UnifiedUI:onSetupShowReader()
    self:close()
end

function UnifiedUI:onCloseDocument()
    if self.reader then
        self:close()
        self.reader:detach()
        self.reader = nil
    else
        self:close()
    end
    self.audio_session = nil
end

function UnifiedUI:onPageUpdate(page)
    if self.reader and self.reader.progress then self.reader:updateProgress(page) end
end

function UnifiedUI:onPosUpdate(_, page)
    self:onPageUpdate(page)
end

function UnifiedUI:onSetDimensions()
    if self.reader and self.reader.header then self.reader:resize() end
end

function UnifiedUI:runSource(tag, work, done, source)
    if source and source.local_only then
        local ok, result, err = pcall(work)
        if ok then done(true, result, err) else done(false, nil, result) end
        return
    end
    local async = self.library.async
    if not async then done(false, nil, "内容源暂不可用"); return end
    local ok, err = pcall(async.run, work, done, { poll_interval = 0.2, timeout = 45, tag = tag })
    if not ok then done(false, nil, err) end
end

function UnifiedUI:_page(field, opts)
    self:_closeDialog(field)
    opts.on_close = function(view)
        if self[field] == view then self[field] = nil end
        -- 播放页等关闭后回到书架，播放条要立即反映当前状态。
        if self.refreshMiniPlayer then self:refreshMiniPlayer() end
    end
    local page = require("unified.ui.page").show(opts)
    self[field] = page
    return page
end

function UnifiedUI:_selectedBooks(books)
    if self.mode == "recent" then return Library.recentBooks(books, 6) end
    local pinned = self:_pinnedSet()
    for _, book in ipairs(books) do book.pinned = pinned[book.uid] == true or nil end
    return Library.selectBooks(books, {
        sort = self.sort_key,
        asc = self.sort_asc,
        filter = self.filter_text,
        state = self.state_filter,
        pinned = pinned,
    })
end

local PINNED_KEY = "potatoreader_pinned_books"

function UnifiedUI:_pinnedSet()
    local saved = G_reader_settings:readSetting(PINNED_KEY)
    local set = {}
    if type(saved) == "table" then
        for _, uid in ipairs(saved) do set[uid] = true end
    end
    return set
end

function UnifiedUI:isPinned(book)
    return self:_pinnedSet()[book.uid] == true
end

--- 置顶 / 取消置顶；置顶的书无论怎么排序都排在书架最前面。
function UnifiedUI:togglePin(book)
    local set = self:_pinnedSet()
    local now_pinned = not set[book.uid]
    set[book.uid] = now_pinned or nil
    local list = {}
    for uid in pairs(set) do list[#list + 1] = uid end
    table.sort(list)
    G_reader_settings:saveSetting(PINNED_KEY, list)
    G_reader_settings:flush()
    book.pinned = now_pinned or nil
    self:_showInfo(now_pinned and "已置顶" or "已取消置顶")
    if self.view and self.mode == "shelf" then self:_render(true) end
    return now_pinned
end

function UnifiedUI:_viewState(total, loading)
    local sources = self.registry:list(true)
    local prefix = #sources == 1 and (sources[1].name .. " · ") or ""
    local state = {
        mode = self.mode, subtitle = prefix .. tostring(total) .. " 本藏书",
        wifi_on = NetworkMgr:isWifiOn(), loading = loading == true,
        empty_text = "书架暂无藏书",
    }
    if self.mode == "recent" then
        state.meta = "最近阅读 · 最多 6 本"
        state.empty_text = "暂无阅读记录"
    elseif self.filter_text ~= "" then
        state.meta = "搜索 · " .. self.filter_text
        state.empty_text = "没有找到匹配的书籍"
    elseif self.state_filter ~= "all" then
        state.meta = "筛选 · " .. Library.filterLabel(self.state_filter)
        state.empty_text = "没有「" .. Library.filterLabel(self.state_filter) .. "」的书"
    else
        for _, sort in ipairs(SORTS) do
            if sort.key == self.sort_key then
                state.meta = sort.label .. (self.sort_asc and " · 正序" or " · 倒序")
                break
            end
        end
    end
    return state
end

function UnifiedUI:_render(reset, loading, books)
    if self.view then
        books = books or self.library:allBooks()
        self.view:setBooks(self:_selectedBooks(books), self:_viewState(#books, loading), reset)
    end
end

function UnifiedUI:setMode(mode)
    if mode ~= "recent" and mode ~= "shelf" or self.mode == mode then return end
    self.mode = mode
    self:_render(true, self.library:snapshot().loading)
end

function UnifiedUI:storeSources()
    local sources = {}
    for _, source in ipairs(self.registry:list(true)) do
        if type(source.fetchStore) == "function" then sources[#sources + 1] = source end
    end
    return sources
end

function UnifiedUI:showStore(source)
    local sources = self:storeSources()
    if not source and #sources > 1 then
        local rows = {}
        for _, candidate in ipairs(sources) do
            rows[#rows + 1] = {
                label = candidate.name,
                active = self.store and self.store.source == candidate,
                callback = function() self:showStore(candidate) end,
            }
        end
        return self:_page("_dialog", { title = "选择书城", rows = rows })
    end
    source = source or sources[1]
    if not source then self:_showInfo("书城暂不可用，请先配置内容源"); return end
    self:_closeDialog("_dialog")
    if self.store then
        if self.store.source == source then return self.store end
        self.store:close()
    end
    return require("unified.store").show(self, source, #sources > 1)
end

function UnifiedUI:onNetworkConnected()
    if self.view then self.view:setWifi(NetworkMgr:isWifiOn()) end
    if self.store and self.store.view then self.store.view:setWifi(NetworkMgr:isWifiOn()) end
    self:followCache()
end

local FOLLOW_CACHE = "potatoreader_follow_cache"
local FOLLOW_CACHE_AT = "potatoreader_follow_cache_at"
local FOLLOW_CACHE_COUNT = 10
local FOLLOW_CACHE_INTERVAL = 6 * 3600

function UnifiedUI:followCacheEnabled()
    return G_reader_settings:readSetting(FOLLOW_CACHE) == true
end

function UnifiedUI:setFollowCache(enabled)
    G_reader_settings:saveSetting(FOLLOW_CACHE, enabled == true)
    G_reader_settings:flush()
end

--- 追更缓存：开启后，连上 Wi-Fi 时自动缓存「正在读的那本书」后续 10 章。
--- 默认关闭；同一本书 6 小时内只触发一次；已读完的书不缓存；静默进行，进度可在「缓存任务」查看。
function UnifiedUI:followCache()
    if not self:followCacheEnabled() or not NetworkMgr:isWifiOn() then return false end
    self:_setup()
    local recent = Library.recentBooks(self.library:allBooks(), 1)[1]
    if not recent then return false end
    local fraction = Models.progressFraction(recent)
    if fraction and fraction >= 1 then return false end
    local source = self:_sourceFor(recent)
    if not source or type(source.cacheBook) ~= "function" then return false end
    local stamps = G_reader_settings:readSetting(FOLLOW_CACHE_AT)
    if type(stamps) ~= "table" then stamps = {} end
    local now = os.time()
    if stamps[recent.uid] and now - stamps[recent.uid] < FOLLOW_CACHE_INTERVAL then return false end
    local request = Models.cacheRequest(recent, FOLLOW_CACHE_COUNT)
    if not request then return false end
    stamps[recent.uid] = now
    G_reader_settings:saveSetting(FOLLOW_CACHE_AT, stamps)
    G_reader_settings:flush()
    -- 等网络稳定几秒再开始，别和刚恢复的同步抢带宽。
    UIManager:scheduleIn(5, function()
        local ok, err = self.cache_service:execute(request)
        if not ok then logger.warn("[unified_ui] follow cache failed:", tostring(err)) end
    end)
    return true
end

UnifiedUI.onNetworkDisconnected = UnifiedUI.onNetworkConnected
UnifiedUI.onResume = UnifiedUI.onNetworkConnected

function UnifiedUI:toggleWifi()
    local update = function() self:onNetworkConnected() end
    if NetworkMgr:isWifiOn() then
        NetworkMgr:toggleWifiOff(update, true)
    else
        NetworkMgr:toggleWifiOn(update, false, true)
    end
end

function UnifiedUI:showGlobalSettings()
    local menu = self.ui and self.ui.menu
    if not menu or not menu.onShowMenu then return end
    if not menu.tab_item_table then menu:setUpdateItemTable() end
    for index, tab in ipairs(menu.tab_item_table or {}) do
        if tab.icon == "appbar.settings" then
            return menu:onShowMenu(index)
        end
    end
    return menu:onShowMenu(2)
end

function UnifiedUI:showWelcome()
    if G_reader_settings:readSetting(WELCOME_SKIPPED) then return end
    local active = G_reader_settings:readSetting(WELCOME_ACTIVE)
    local rows, connected = {}, false
    for _, source in ipairs(self.registry:list(false)) do
        local ready = source.accountReady and source:accountReady()
        connected = connected or ready
        if source.login and source.welcome_hint then
            local hint = source.welcome_hint
            local callback
            if ready then
                hint = source.ready_label or "已登录"
            else
                if source.showAuthorization and G_reader_settings:readSetting(welcomeAuthorizationKey(source)) then
                    hint = "导入书架"
                end
                callback = function() self:_loginSource(source, self._welcome) end
            end
            rows[#rows + 1] = { label = source.welcome_label or source.name, hint = hint, callback = callback }
        end
    end
    if not active then
        if connected then return end
        G_reader_settings:saveSetting(WELCOME_ACTIVE, true)
        G_reader_settings:flush()
    end

    rows[#rows + 1] = { label = connected and "进入书架" or "跳过", secondary = true, callback = function()
        G_reader_settings:saveSetting(WELCOME_SKIPPED, true)
        G_reader_settings:flush()
        self:open()
    end }
    if self._welcome then
        self._welcome:update(rows, 1)
        return self._welcome
    end
    return self:_page("_welcome", {
        title = "PotatoReader",
        layout = "welcome",
        rows = rows,
    })
end

function UnifiedUI:open()
    self:_setup()
    self:close()
    local welcome = self:showWelcome()
    if welcome then return welcome end
    local cached = self.library:loadCached()
    local BookGrid = require("unified.ui.book_grid")
    local self_ref = self
    local opts = self:_viewState(#cached)
    opts.title = "PotatoReader"
    opts.keep_home = true
    opts.books = self:_selectedBooks(cached)
    -- 读过的书点按直接续读，长按看详情；没读过的书两种手势都进详情。
    opts.on_select = function(book) self_ref:openFromShelf(book) end
    opts.on_hold = function(book) self_ref:showBook(book) end
    opts.on_actions = function() self_ref:showActions() end
    opts.on_refresh = function() self_ref:refresh(true) end
    opts.on_sort = function() self_ref:showSort() end
    opts.on_store = function() self_ref:showStore() end
    opts.on_shelf = function() self_ref:setMode("shelf") end
    opts.on_recent = function() self_ref:setMode("recent") end
    opts.on_audiobooks = function() self_ref:showAudiobooks() end
    opts.on_bluetooth = function() self_ref:showBluetooth() end
    opts.on_wifi = function() self_ref:toggleWifi() end
    opts.on_settings = function() self_ref:showGlobalSettings() end
    opts.on_exit = function() self_ref:confirmExitToKindle() end
    opts.on_page_changed = function(_, first, last, view)
        self_ref:_loadPageCovers(view, first, last)
    end
    opts.on_close = function() self_ref.view = nil end
    opts.on_mini_player = function() require("unified.ui.now_playing").show(self_ref) end
    opts.mini_player = require("unified.ui.now_playing").summary(self)
    self.view = BookGrid.show(opts)
    self:refresh(false)
    return self.view
end

--- 书架底部的「正在播放」条跟随播放状态：开始、暂停、停止、定时关闭后都会同步。
function UnifiedUI:refreshMiniPlayer()
    local view = self.view
    if not view or not view.setMiniPlayer then return false end
    return view:setMiniPlayer(require("unified.ui.now_playing").summary(self))
end

function UnifiedUI:showAudiobooks(book)
    return require("unified.ui.audiobooks").show(self,book)
end

function UnifiedUI:isKindleAudio()
    local device = require("device")
    return device.isKindle and device:isKindle()
end

function UnifiedUI:showBluetooth(return_action)
    local panel=require("unified.ui.bluetooth_panel").show(self, return_action)
    local close=panel.on_close
    panel.on_close=function(view)
        if close then close(view) end
        if self._audiobooks and self._audiobooks.refreshAudio then self._audiobooks:refreshAudio() end
    end
    return panel
end

function UnifiedUI:showPlainTTS(selection, options)
    return require("unified.ui.plain_tts").show(self, selection, options)
end

function UnifiedUI:showGeneratedAudio(book)
    return require("unified.ui.generated_shelf").show(self,book)
end

function UnifiedUI:closePlainTTS()
    for _, field in ipairs({ "_tts_input", "_tts_prompt", "_tts_voices", "_tts" }) do
        self:_closeDialog(field)
    end
end

function UnifiedUI:refresh(force_refresh)
    self:_setup()
    if self.library:snapshot().loading then return false end
    if force_refresh then self:_render(false, true) end
    return self.library:refresh({ force_refresh = force_refresh == true }, function(books, status)
        if not self.view then return end
        self:_render(false, status.loading, books)
        if (#books == 0 or force_refresh) and not status.loading then
            if next(status.errors) then
                local _, message = next(status.errors)
                self:_showInfo("书架刷新失败：" .. Errors.text(message))
            elseif #self.registry:list(true) == 0 then
                self:_showInfo("未找到可用的内容源，请在书架操作中配置内容源")
            end
        end
    end)
end

function UnifiedUI:showActions()
    local function after_close(action)
        return function()
            self:_closeDialog("_dialog")
            action()
        end
    end
    local rows = {
        { label = "搜索书架", callback = after_close(function() self:showSearch() end) },
        { label = "排序方式", callback = after_close(function() self:showSort() end) },
        { label = "刷新书架", callback = after_close(function() self:refresh(true) end) },
        { label = "内容源状态", callback = after_close(function() self:showSources() end) },
        { label = "书城", callback = after_close(function() self:showStore() end) },
    }
    for _, source in ipairs(self.registry:list(true)) do
        if type(source.downloadJobs) == "function" then
            rows[#rows + 1] = { label = "缓存任务", callback = after_close(function() self:showDownloadJobs() end) }
            break
        end
    end
    for _, source in ipairs(self.registry:list(true)) do
        if type(source.cacheBook) == "function" then
            rows[#rows + 1] = {
                label = "追更缓存", hint = self:followCacheEnabled() and "开" or "关",
                subtitle = "连上 Wi-Fi 时自动缓存正在读的书后续 10 章",
                callback = after_close(function()
                    self:setFollowCache(not self:followCacheEnabled())
                    self:showActions()
                end),
            }
            break
        end
    end
    local Device = require("device")
    if Device.isKindle and Device:isKindle() then
        rows[#rows + 1] = {
            label = "退出到 Kindle 原厂系统",
            callback = after_close(function() self:confirmExitToKindle() end),
        }
    end
    return self:_page("_dialog", { title = "书架操作", subtitle = "PotatoReader", rows = rows })
end

function UnifiedUI:confirmExitToKindle()
    UIManager:show(require("ui/widget/confirmbox"):new{
        text = "退出 KOReader，返回 Kindle 原厂系统？",
        ok_text = "退出",
        ok_callback = function()
            self:close()
            UIManager:broadcastEvent(require("ui/event"):new("Exit"))
        end,
    })
end

function UnifiedUI:showSort()
    local rows = {}
    for _, sort in ipairs(SORTS) do
        local key = sort.key
        local active = self.sort_key == key
        local default_ascending = key == "title" or key == "source" or key == "added"
        local ascending = active and self.sort_asc or not active and default_ascending
        rows[#rows + 1] = {
            label = sort.label, active = active, hint = ascending and "正序" or "倒序",
            callback = function()
                if self.sort_key == key then self.sort_asc = not self.sort_asc
                else self.sort_key, self.sort_asc = key, default_ascending end
                self:_closeDialog("_sort_dialog")
                self.mode = "shelf"
                self:_render(true)
            end,
        }
    end
    table.insert(rows, 1, {
        label = "筛选", hint = Library.filterLabel(self.state_filter), subtitle = "在读 / 未读 / 已读完 / 有更新 / 已缓存",
        callback = function() self:_closeDialog("_sort_dialog"); self:showFilter() end,
    })
    return self:_page("_sort_dialog", { title = "排序与筛选", rows = rows })
end

function UnifiedUI:showFilter()
    local rows = {}
    for _, filter in ipairs(Library.FILTERS) do
        local key = filter.key
        rows[#rows + 1] = {
            label = filter.label, active = self.state_filter == key,
            callback = function()
                self:_closeDialog("_filter_dialog")
                self.state_filter = key
                self.filter_text = ""
                self.mode = "shelf"
                self:_render(true)
            end,
        }
    end
    return self:_page("_filter_dialog", { title = "书架筛选", subtitle = "当前：" .. Library.filterLabel(self.state_filter), rows = rows })
end

function UnifiedUI:showSearch()
    self:_closeDialog("_search_dialog")
    local self_ref = self
    local dialog
    dialog = InputDialog:new{
        title = "搜索「PotatoReader」",
        input = self.filter_text or "",
        input_hint = "书名 / 作者 / 内容源，留空清除",
        buttons = {{{
            text = "取消",
            callback = function() self_ref:_closeDialog("_search_dialog") end,
        }, {
            text = "确定",
            is_enter_default = true,
            callback = function()
                local text = dialog:getInputText() or ""
                self_ref.filter_text = text:match("^%s*(.-)%s*$") or ""
                self_ref:_closeDialog("_search_dialog")
                self_ref.mode = "shelf"
                self_ref:_render(true)
            end,
        }}},
    }
    self._search_dialog = dialog
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function UnifiedUI:_onSourceChanged(source)
    self:_closeDialog("_chapters")
    self:_closeDialog("_detail")
    if self.store then self.store:close() end
    self.library:clearSource(source.id)
    self:_render(true)
    if self.view then self:refresh(true) end
end

function UnifiedUI:_loginSource(source, welcome)
    if not source.configure_when_unavailable and source.isAvailable and not source:isAvailable() then
        self:_showInfo(source.unavailable_hint or "内容源暂不可用")
        return
    end
    local authorization_key = welcome and source.showAuthorization and welcomeAuthorizationKey(source)
    local authorize = authorization_key and not G_reader_settings:readSetting(authorization_key)
    local action = authorize and source.showAuthorization or source.login
    local ok, started, err = pcall(action, source, function()
        if authorize then
            G_reader_settings:saveSetting(authorization_key, true)
            G_reader_settings:flush()
        end
        UIManager:nextTick(function()
            if welcome and self._welcome == welcome then
                self:showWelcome()
            elseif self.view then
                self:_onSourceChanged(source)
            end
        end)
    end)
    if not ok or started == false then
        self:_showInfo(err or "暂时无法打开内容源设置")
    end
end

function UnifiedUI:showSources()
    local rows = {}
    for _, source in ipairs(self.registry:list(false)) do
        local available = type(source.isAvailable) ~= "function" or source:isAvailable()
        local configurable = source.configure_when_unavailable
        local ready = source.accountReady and source:accountReady()
        local status = available and (source.accountReady and not ready and "未登录" or "已连接") or "不可用"
        if configurable then status = ready and (source.ready_label or "已配置") or "未配置" end
        local books = self.library.by_source[source.id] or {}
        rows[#rows + 1] = { label = source.name, hint = status, subtitle = string.format("%d 本藏书", #books) }
        if (available or configurable) and source.login and source.accountReady then
            rows[#rows + 1] = {
                label = source.login_label or (source.name .. "扫码登录"), hint = ready and (source.ready_label or "已配置") or "未配置",
                callback = function()
                    if configurable then self:_closeDialog("_dialog") end
                    self:_loginSource(source)
                end,
            }
        end
    end
    return self:_page("_dialog", { title = "内容源", rows = rows, empty_text = "尚未注册内容源" })
end

function UnifiedUI:_sourceFor(book)
    return book and self.registry:get(book.source) or nil
end

local TAP_HINT_SHOWN = "potatoreader_tap_hint_shown"

--- 书架上点按一本书：已有阅读记录就直接续读，省掉详情页这一步。
function UnifiedUI:openFromShelf(book)
    local source = self:_sourceFor(book)
    if not (source and type(source.openBook) == "function" and Models.hasReadingHistory(book)) then
        return self:showBook(book)
    end
    if not G_reader_settings:readSetting(TAP_HINT_SHOWN) then
        G_reader_settings:saveSetting(TAP_HINT_SHOWN, true)
        G_reader_settings:flush()
        self:_showInfo("点按封面继续阅读，长按查看详情、目录和缓存", 4)
    end
    local ok, err = source:openBook(book)
    if not ok then self:_showInfo("无法打开书籍：" .. Errors.text(err)) end
    return ok
end

function UnifiedUI:showBook(book, in_store)
    local source = self:_sourceFor(book)
    if not source then self:_showInfo("内容源不可用"); return end
    if type(source.cacheInfo) == "function" then pcall(source.cacheInfo, source, book) end
    if not book.cover_path and type(source.coverInfo) == "function" then
        local ok, info = pcall(source.coverInfo, source, book)
        if ok and info and info.cached then book.cover_path = info.path end
    end
    local rows = {}
    if type(source.openBook) == "function" then
        rows[#rows + 1] = {
            label = Models.hasReadingHistory(book) and "继续阅读" or "开始阅读",
            hint = book.read_chapters > 0 and string.format("第 %d 章", book.read_chapters) or nil,
            primary = true,
            callback = function()
                local ok, err = source:openBook(book)
                if not ok then self:_showInfo("无法打开书籍：" .. Errors.text(err)) end
            end,
        }
    elseif type(source.readingLink) == "function" and type(source.showReadingLink) == "function"
            and source:readingLink(book) then
        rows[#rows + 1] = {
            label = "手机扫码打开", primary = true,
            callback = function() source:showReadingLink(book) end,
        }
    end
    if type(source.fetchChapters) == "function" and (not source.hasChapters or source:hasChapters(book)) then
        rows[#rows + 1] = { label = "章节目录", callback = function() self:showChapters(book) end }
    end
    if type(source.cacheBook) == "function" then
        rows[#rows + 1] = {
            label = "离线缓存", hint = string.format("%d 章", book.cache_count),
            callback = function() self:showCacheOptions(book) end,
        }
    end
    if in_store and type(source.addToShelf) == "function" then
        rows[#rows + 1] = { label = "加入书架", callback = function()
            source:addToShelf(book, function(ok)
                if ok then self:refresh(true) end
            end)
        end }
    end
    -- 听书入口合并成一个：本地有声书、MiMo 生成都在里面选。
    rows[#rows + 1] = { label = "听书", subtitle = "本地有声书、生成有声书、播放管理", callback = function()
        self:showBookListen(book, source)
    end }
    if book.description ~= "" then
        rows[#rows + 1] = { label = "简介", hint = "全文", callback = function() self:showIntro(book) end }
    end
    if not in_store then
        rows[#rows + 1] = { label = self:isPinned(book) and "取消置顶" or "置顶到书架最前",
            callback = function()
                self:_closeDialog("_detail")
                self:togglePin(book)
            end }
    end
    return self:_page("_detail", {
        title = "书籍详情", subtitle = book.source_name, rows = rows,
        hero = {
            title = book.title, source_name = book.source_name, author = book.author,
            cover_path = book.cover_path, description = book.description,
            meta = Models.progressText(book) .. " · " .. Models.statusText(book),
        },
    })
end

function UnifiedUI:showChapters(book)
    local source = self:_sourceFor(book)
    if not source or not source.fetchChapters then self:_showInfo("目录暂不可用"); return end
    local page = self:_page("_chapters", {
        title = "章节目录", subtitle = book.title, empty_text = "正在获取章节…",
        action_label = "刷新", on_action = function() self:showChapters(book) end,
    })
    self:runSource("unified_chapters", function() return source:fetchChapters(book) end,
        function(ok, result, err)
            if page.closed then return end
            if not ok or type(result) ~= "table" then
                page.empty_text = Errors.text(err or result, "未获取到章节")
                page:update()
                return
            end
            local rows, current = {}, nil
            for row, chapter in ipairs(result.entries) do
                local entry = chapter
                local active = tostring(book.current_chapter_id) == entry.chapter_id
                if active then current = row end
                local item = {
                    label = entry.title, active = active,
                    hint = active and "当前章节" or entry.cached and "已缓存" or nil,
                }
                if type(source.openChapter) == "function" then
                    item.callback = function()
                        local opened, message = source:openChapter(book, result.chapters, entry.index)
                        if opened then self:_closeDialog("_chapters"); self:_closeDialog("_detail")
                        else self:_showInfo("无法打开章节：" .. Errors.text(message)) end
                    end
                end
                rows[#rows + 1] = item
            end
            page.subtitle = book.title .. " · " .. tostring(#rows) .. " 章"
            page.empty_text = "未获取到章节"
            page:update(rows, 1)
            if current then page:update(nil, math.ceil(current / page.per_page)) end
        end, source)
    return page
end

--- 详情页的「听书」：本地有声书与 MiMo 生成合并成一个入口。
function UnifiedUI:showBookListen(book, source)
    local function after_close(action)
        return function() self:_closeDialog("_listen"); action() end
    end
    local rows = {
        { label = "本地有声书", subtitle = "关联本地音频、预加载和播放管理",
            callback = after_close(function() self:showAudiobooks(book) end) },
    }
    if source and source.audioCatalog and source.audioText then
        rows[#rows + 1] = { label = "生成有声书", hint = "MiMo", subtitle = "选章生成并保存到有声书架",
            callback = after_close(function() require("unified.ui.generated_shelf").generate(self, book) end) }
        rows[#rows + 1] = { label = "有声书架", subtitle = "已生成的章节与朗读片段",
            callback = after_close(function() self:showGeneratedAudio(book) end) }
    end
    return self:_page("_listen", { title = "听书", subtitle = book.title, rows = rows })
end

--- 简介全文：详情页空间有限，完整内容放在单独一页。
function UnifiedUI:showIntro(book)
    return self:_page("_intro", {
        title = "简介", subtitle = book.title, transcript = book.description,
        rows = {{ label = "返回", callback = function() self:_closeDialog("_intro") end }},
    })
end

--- 阅读时直接翻到上一章（delta = -1）或下一章（delta = 1）。
--- current 是当前章在目录中的序号；读不到时退回目录，让用户自己选。
function UnifiedUI:openAdjacentChapter(book, current, delta)
    local source = self:_sourceFor(book)
    if not source or not source.fetchChapters or not source.openChapter then
        self:_showInfo("目录暂不可用")
        return false
    end
    if type(current) ~= "number" or current < 1 then return self:showChapters(book) end
    local step = delta < 0 and -1 or 1
    self:runSource("unified_chapter_step", function() return source:fetchChapters(book) end,
        function(ok, result, err)
            if not ok or type(result) ~= "table" then
                self:_showInfo("目录获取失败：" .. Errors.text(err or result, "请稍后重试"))
                return
            end
            local entry
            for _, candidate in ipairs(result.entries) do
                if candidate.index == current + step then entry = candidate; break end
            end
            if not entry then
                self:_showInfo(step < 0 and "已经是第一章" or "已经是最后一章")
                return
            end
            local opened, message = source:openChapter(book, result.chapters, entry.index)
            if not opened then self:_showInfo("无法打开章节：" .. Errors.text(message)) end
        end, source)
    return true
end

--- 阅读栏的「听」：有声书、纯朗读、边看边听和有声书架集中在一处。
function UnifiedUI:showListenMenu(book)
    local Player = require("unified.ui.now_playing")
    local function after_close(action)
        return function()
            self:_closeDialog("_listen")
            action()
        end
    end
    local rows = {}
    local playing = Player.summary(self)
    if playing then
        rows[#rows + 1] = { label = playing, icon = "headphones", subtitle = "点按打开播放器",
            primary = true, active = true, callback = after_close(function() Player.show(self) end) }
    end
    rows[#rows + 1] = { label = "朗读本页或本章", subtitle = "MiMo 纯朗读，原文直读",
        callback = after_close(function() self:showPlainTTS() end) }
    rows[#rows + 1] = { label = "边看边听", subtitle = "朗读时同步显示原文",
        callback = after_close(function() self:showPlainTTS(nil, { follow = true }) end) }
    rows[#rows + 1] = { label = "有声书", subtitle = "本地音频与预加载",
        callback = after_close(function() self:showAudiobooks(book) end) }
    if self.showGeneratedAudio then
        rows[#rows + 1] = { label = "有声书架", subtitle = "已生成的章节与朗读片段",
            callback = after_close(function() self:showGeneratedAudio(book) end) }
    end
    return self:_page("_listen", { title = "听", subtitle = book and book.title or "PotatoReader", rows = rows })
end

function UnifiedUI:showCacheOptions(book)
    local source = self:_sourceFor(book)
    if not source then self:_showInfo("内容源不可用"); return end
    if type(source.cacheInfo) == "function" then pcall(source.cacheInfo, source, book) end
    local rows = {}
    for _, count in ipairs({ 10, 20, 30 }) do
        local chapters = count
        rows[#rows + 1] = {
            label = string.format("缓存后续 %d 章", chapters),
            callback = function()
                local request, err = Models.cacheRequest(book, chapters)
                if not request then self:_showInfo(err); return end
                self:_closeDialog("_cache")
                local ok, execute_err = self.cache_service:execute(request)
                if not ok then self:_showInfo("缓存启动失败：" .. Errors.text(execute_err)) end
            end,
        }
    end
    return self:_page("_cache", {
        title = "离线缓存", subtitle = book.title,
        action_label = "任务", on_action = function() self:showDownloadJobs() end,
        hero = {
            title = book.title, author = book.author, source_name = book.source_name,
            cover_path = book.cover_path,
            meta = string.format("已缓存 %d 章", book.cache_count),
            description = "从当前阅读进度之后开始，已有缓存会自动跳过。",
        },
        rows = rows,
    })
end

function UnifiedUI:showDownloadJobs()
    local page = self:_page("_download_jobs", { title = "缓存任务", subtitle = "进度与最近记录", empty_text = "暂无缓存任务" })
    local statuses = { downloading = "进行中", completed = "已完成", cancelled = "已取消", interrupted = "已中断", failed = "失败" }
    local previous
    local function update()
        if page.closed then return end
        local rows, summary = {}, {}
        local function add(job)
            local title = job.book_title or job.book_id or "离线缓存"
            local progress = string.format("%d / %d 章", job.current or 0, job.total or 0)
            local status = statuses[job.status] or "已结束"
            rows[#rows + 1] = { label = title, subtitle = progress, hint = status, active = job.status == "downloading" }
            summary[#summary + 1] = title .. progress .. status
        end
        for _, source in ipairs(self.registry:list(true)) do
            if type(source.downloadJobs) == "function" then
                local job, history = source:downloadJobs()
                if job then add(job) end
                for _, previous_job in ipairs(history) do add(previous_job) end
            end
        end
        local fingerprint = table.concat(summary, "\n")
        if previous ~= fingerprint then previous = fingerprint; page:update(rows) end
        UIManager:scheduleIn(1.5, update)
    end
    update()
    return page
end

function UnifiedUI:showReaderSettings(chrome)
    if not chrome.ui.document then return end
    if self._reader_settings then return self._reader_settings end
    chrome:setBarsVisible(false)
    local Typography = require("unified.ui.typography")
    self._reader_settings = Typography.show(chrome, function(sheet)
        if self._reader_settings == sheet then self._reader_settings = nil end
    end)
    return self._reader_settings
end

function UnifiedUI:_ownsView(view)
    return self.view == view or (self.store and self.store.view == view)
end

function UnifiedUI:_loadPageCovers(view, first, last)
    if not view or not self:_ownsView(view) or not view.item_table then return end
    local previous = view.cover_job
    view.cover_job = nil
    if previous and previous.handle then previous.handle.cancel() end
    local job = { missing = {}, index = 1 }
    view.cover_job = job

    -- Resolve this page's local images before queueing any network work.
    UIManager:scheduleIn(0.2, function()
        if view.cover_job ~= job or not self:_ownsView(view) then return end
        for i = first, last do
            local entry = view.item_table[i]
            local book = entry and entry.book
            local source = book and self:_sourceFor(book)
            if source and source.coverInfo and source.fetchCover then
                local ok, info = pcall(source.coverInfo, source, book)
                if ok and info and info.path then
                    if info.cached then
                        view:updateCover(book.uid, info.path)
                    elseif info.url and info.url ~= "" then
                        job.missing[#job.missing + 1] = book
                    end
                end
            end
        end
        self:_loadNextCover(view, job)
    end)
end

function UnifiedUI:_loadNextCover(view, job)
    if view.cover_job ~= job or not self:_ownsView(view) then return end
    local book = job.missing[job.index]
    local async = self.library.async
    if not book or not async or not async.run then
        view.cover_job = nil
        return
    end
    local source = self:_sourceFor(book)
    local function complete(success, path)
        if view.cover_job ~= job or not self:_ownsView(view) then return end
        job.handle = nil
        if success and path then view:updateCover(book.uid, path) end
        job.index = job.index + 1
        UIManager:scheduleIn(0.05, function() self:_loadNextCover(view, job) end)
    end
    local index = job.index
    local ok, handle = pcall(async.run, function() return source:fetchCover(book) end, complete,
        { poll_interval = 0.125, timeout = 30, tag = "unified_ui_covers" })
    if not ok then
        complete(false)
    elseif job.index == index and type(handle) == "table" and type(handle.cancel) == "function" then
        job.handle = handle
    end
end

function UnifiedUI:addToMainMenu(menu_items)
    local self_ref = self
    if self.ui and self.ui.document then
        menu_items.potato_audiobooks = {
            text = "有声书", sorting_hint = "tools",
            callback = function() self_ref:showAudiobooks(self_ref.reader and self_ref.reader.session.book) end,
        }
        menu_items.potato_plain_tts = {
            text = "纯朗读 · MiMo", sorting_hint = "tools",
            callback = function() self_ref:showPlainTTS() end,
        }
    end
    menu_items.unified_ui = {
        text = _("PotatoReader"),
        sorting_hint = "tools",
        callback = function() self_ref:open() end,
    }
end

function UnifiedUI:onDispatcherRegisterActions()
    local ok, Dispatcher = pcall(require, "dispatcher")
    if not ok or not Dispatcher or not Dispatcher.registerAction then return end
    Dispatcher:registerAction("unified_ui_bookshelf", {
        event = "UnifiedUIBookshelf",
        title = _("PotatoReader"),
        filemanager = true,
        reader = true,
    })
end

function UnifiedUI:onUnifiedUIBookshelf()
    self:open()
    return true
end

return UnifiedUI
