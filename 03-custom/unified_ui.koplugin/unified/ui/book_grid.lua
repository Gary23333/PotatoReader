-- 原生书架视图。只读取统一书籍模型，内容动作由控制器提供。
local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local logger = require("logger")

local Models = require("unified.models")
local Screen = Device.screen
local ICON_DIR = debug.getinfo(1, "S").source:match("^@(.*)/book_grid%.lua$") .. "/icons"
local BLACK, WHITE = Blitbuffer.COLOR_BLACK, Blitbuffer.COLOR_WHITE
local DIVIDER, MUTED, PAPER = Blitbuffer.COLOR_GRAY_C, Blitbuffer.COLOR_GRAY_5, Blitbuffer.COLOR_GRAY_E

local BookGrid = InputContainer:extend{ covers_fullscreen = true, stop_events_propagation = true }
BookGrid.COLS = 3
BookGrid.ROWS = 2

local function scale(value)
    return math.max(1, math.floor(Screen:scaleBySize(value) + 0.5))
end

local function text(value, size, opts)
    opts = opts or {}
    return TextWidget:new{
        text = value, face = Font:getFace("smallinfofont", size),
        fgcolor = opts.color or BLACK, bold = opts.bold, max_width = opts.width,
    }
end

local function icon(name, size, dimmed)
    return ImageWidget:new{
        file = ICON_DIR .. "/" .. name .. ".svg", width = size, height = size,
        alpha = true, dim = dimmed,
    }
end

-- FrameContainer records the painted bounds, including layouts nested inside rows.
local function box(child, width, height, background)
    return FrameContainer:new{
        margin = 0, padding = 0, bordersize = 0, background = background,
        CenterContainer:new{ dimen = Geom:new{ w = width, h = height }, child },
    }
end

local function strip(width, height, color)
    local space = Widget:new{ dimen = Geom:new{ w = width, h = height } }
    return FrameContainer:new{ padding = 0, bordersize = 0, background = color, space }
end

local function spacer(height)
    return VerticalSpan:new{ width = height }
end

-- slop 向外扩大命中区域（l/r/u/d），让显示很小的按钮也有足够的触控面积。
local function hit(widget, pos, slop)
    local dimen = widget.dimen
    if not dimen then return false end
    if not slop then return dimen:contains(pos) end
    return pos.x >= dimen.x - (slop.l or 0) and pos.x < dimen.x + dimen.w + (slop.r or 0)
        and pos.y >= dimen.y - (slop.u or 0) and pos.y < dimen.y + dimen.h + (slop.d or 0)
end

-- 书名最多两行：先按宽度二分出第一行能放下的字数，剩余部分自动省略。
local TITLE_SIZE = 15
local function titleLines(value, width)
    local whole = text(value, TITLE_SIZE, { bold = true })
    local fits = whole:getSize().w <= width
    local height = whole:getSize().h or 0
    whole:free()
    if fits then
        return { text(value, TITLE_SIZE, { bold = true, width = width }) }, height
    end
    local chars = {}
    for ch in tostring(value):gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
    local low, high, best = 1, #chars - 1, 1
    while low <= high do
        local mid = math.floor((low + high) / 2)
        local probe = text(table.concat(chars, "", 1, mid), TITLE_SIZE, { bold = true })
        local ok = probe:getSize().w <= width
        probe:free()
        if ok then best, low = mid, mid + 1 else high = mid - 1 end
    end
    return {
        text(table.concat(chars, "", 1, best), TITLE_SIZE, { bold = true, width = width }),
        text(table.concat(chars, "", best + 1), TITLE_SIZE, { bold = true, width = width }),
    }, height
end

-- 封面下方的细进度条：已读部分为黑色，墨水屏上也清晰。没有进度时只占位，保持行高一致。
local function progressBar(width, fraction)
    local height = scale(3)
    if not fraction or fraction <= 0 then return spacer(height) end
    local filled = math.max(0, math.min(width, math.floor(width * fraction + 0.5)))
    local bar = HorizontalGroup:new{ align = "center" }
    if filled > 0 then bar[#bar + 1] = strip(filled, height, BLACK) end
    if filled < width then bar[#bar + 1] = strip(width - filled, height, PAPER) end
    return bar
end

function BookGrid.metrics(width, height)
    local pad, gap, row_gap = scale(21), scale(13), scale(12)
    local slot_w = math.max(1, math.floor((width - 2 * pad - (BookGrid.COLS - 1) * gap) / BookGrid.COLS))
    local cell_h = math.max(1, math.floor((height - row_gap) / BookGrid.ROWS))
    -- 封面下方依次是进度条、两行书名和一行进度说明。
    local cover_h = math.max(1, cell_h - scale(66))
    local cover_w = math.min(slot_w - 2, math.max(1, math.floor(cover_h / 1.39)))
    cover_h = math.max(1, math.min(cover_h, math.floor(cover_w * 1.39)))
    return {
        cols = BookGrid.COLS, rows = BookGrid.ROWS, perpage = BookGrid.COLS * BookGrid.ROWS,
        gap = gap, row_gap = row_gap, slot_w = slot_w, cell_h = cell_h,
        cover_w = cover_w, cover_h = cover_h,
    }
end

local function makeCover(entry, metrics)
    local cover
    if entry.cover_path then
        cover = ImageWidget:new{
            file = entry.cover_path, width = metrics.cover_w, height = metrics.cover_h,
            scale_factor = 0, file_do_cache = true,
        }
    else
        local title = text(entry.title, 18, { bold = true, width = metrics.cover_w - scale(14) })
        local source = text(entry.source_name, 13, { color = MUTED })
        cover = VerticalGroup:new{ align = "center", title, spacer(scale(9)), source }
    end
    local frame = FrameContainer:new{
        bordersize = 1, color = DIVIDER, padding = 0, margin = 0,
        background = entry.cover_path and WHITE or PAPER,
        CenterContainer:new{ dimen = Geom:new{ w = metrics.cover_w, h = metrics.cover_h }, cover },
    }
    if not entry.badge and not entry.pin then return frame end
    -- 角标：白底黑框，不依赖反色文字。右上是状态（例如「更新」），左上是「顶」（已置顶）。
    local function pill(label, align)
        local widget = FrameContainer:new{
            bordersize = 1, color = BLACK, padding = scale(2), margin = 0, background = WHITE,
            text(label, 12, { bold = true }),
        }
        widget.overlap_align = align
        return widget
    end
    local group = OverlapGroup:new{
        dimen = Geom:new{ w = metrics.cover_w + 2, h = metrics.cover_h + 2 }, frame,
    }
    if entry.badge then group[#group + 1] = pill(entry.badge, "right") end
    if entry.pin then group[#group + 1] = pill("顶", nil) end
    return group
end

function BookGrid.buildEntries(books, opts)
    local entries = {}
    for _, book in ipairs(books or {}) do
        local current = book
        local meta = opts.book_meta and opts.book_meta(current) or Models.progressText(current)
        if not opts.book_meta and current.cache_count and current.cache_count > 0 then
            meta = meta .. " · 缓存 " .. tostring(current.cache_count) .. " 章"
        end
        -- 角标和进度条只属于书架里的书；书城里的书没有阅读进度。
        local badge, fraction, pin
        if not opts.book_meta then
            pin = current.pinned == true or nil
            if Models.statusText(current) == "更新" then badge = "更新" end
            fraction = Models.progressFraction(current)
        end
        entries[#entries + 1] = {
            uid = current.uid, title = current.title, cover_path = current.cover_path,
            source_name = current.source_name or "", meta = meta, book = current,
            badge = badge, fraction = fraction, pin = pin,
            on_tap = function() if opts.on_select then opts.on_select(current) end end,
            on_hold = function() if opts.on_hold then opts.on_hold(current) end end,
        }
    end
    return entries
end

function BookGrid:_button(key, child, width, height, background, slop)
    local target = box(child, width, height, background)
    self.targets[#self.targets + 1] = { key = key, widget = target, slop = slop }
    return target
end

function BookGrid:_header(width, heights)
    local title = text(self.mode == "recent" and "最近阅读" or self.title, 25, { bold = true })
    local summary = self.subtitle or ""
    local caption = text(summary, 14, { color = MUTED, width = width - scale(140) })
    local heading = VerticalGroup:new{ align = "center", title, spacer(scale(4)), caption }
    local side = scale(65)
    local control = self:_button("controls", icon("drawer", scale(25)), width, heights.top)
    local right
    if self.mode ~= "store" then
        right = self:_button("refresh", icon("refresh", scale(23), self.loading), side, heights.title)
    elseif self._grid_opts.on_search then
        right = self:_button("search", text("搜索", 16, { bold = true }), side, heights.title)
    else
        right = Widget:new{ dimen = Geom:new{ w = side, h = heights.title } }
    end
    local title_row = HorizontalGroup:new{
        align = "center",
        self:_button(self.mode == "store" and "back" or "actions",
            self.mode == "store" and text("‹ 返回", 16, { bold = true }) or icon("menu", scale(24)), side, heights.title),
        box(heading, width - 2 * side, heights.title),
        right,
    }

    local pad = scale(21)
    local meta_label = self.loading and "正在刷新…" or self.meta or ""
    local tools_width = scale(76)
    local tools
    if self.mode == "shelf" then
        -- 命中区域向左盖住「最近阅读 · 倒序」，上下各多 6 像素，整行都能点开排序。
        tools = self:_button("sort", text("排序", 14), tools_width, heights.meta, nil,
            { l = width - pad - tools_width, u = scale(6), d = scale(6) })
    elseif self.mode == "store" then
        tools = HorizontalGroup:new{
            align = "center", self:_button("refresh", text("刷新", 14), tools_width, heights.meta),
        }
        if self._grid_opts.on_sources then
            local switch_width = scale(85)
            tools[#tools + 1] = self:_button("sources", text("切换来源", 14), switch_width, heights.meta)
            tools_width = tools_width + switch_width
        end
    else
        tools = Widget:new{ dimen = Geom:new{ w = tools_width, h = 1 } }
    end
    local mode = text(meta_label, 14, { color = MUTED, width = width - pad - tools_width })
    local filler = math.max(0, width - pad - mode:getSize().w - tools_width)
    local meta_row = HorizontalGroup:new{
        align = "center",
        HorizontalSpan:new{ width = pad }, mode, HorizontalSpan:new{ width = filler }, tools,
    }
    local header = VerticalGroup:new{ align = "center", control, title_row, strip(width, 1, DIVIDER) }
    if heights.tabs > 0 then
        local tabs = HorizontalGroup:new{ align = "center" }
        local options = self._grid_opts.store_tabs
        for index, tab in ipairs(options) do
            local slot = math.floor(index * width / #options) - math.floor((index - 1) * width / #options)
            local active = self.store_tab == tab.key
            tabs[index] = self:_button(tab.key, text(tab.label, 16, { bold = active }), slot, heights.tabs, active and PAPER)
        end
        header[#header + 1] = tabs
    end
    header[#header + 1] = box(meta_row, width, heights.meta)
    return header
end

function BookGrid:_grid(width, height, first)
    local metrics = BookGrid.metrics(width, height)
    self._grid_metrics = metrics
    local grid = VerticalGroup:new{ align = "center" }
    self.layout = {}
    self.visible = {}
    if #self.item_table == 0 then
        local empty = text(self.empty_text or "书架为空", 20, { color = MUTED })
        return box(empty, width, height)
    end
    for r = 1, metrics.rows do
        local row = HorizontalGroup:new{ align = "top" }
        local cells = {}
        for column = 1, metrics.cols do
            if column > 1 then row[#row + 1] = HorizontalSpan:new{ width = metrics.gap } end
            local index = first - 1 + (r - 1) * metrics.cols + column
            local entry = self.item_table[index]
            if entry then
                entry.idx = index
                local cover = makeCover(entry, metrics)
                local cover_slot = CenterContainer:new{
                    dimen = Geom:new{ w = metrics.slot_w, h = metrics.cover_h + 2 }, cover,
                }
                local lines, line_h = titleLines(entry.title, metrics.slot_w - scale(6))
                local stack = VerticalGroup:new{
                    align = "center",
                    cover_slot, spacer(scale(3)),
                    progressBar(metrics.cover_w + 2, entry.fraction), spacer(scale(3)),
                    lines[1],
                }
                -- 单行书名也预留第二行的高度，让同一行的进度说明对齐。
                if lines[2] then stack[#stack + 1] = lines[2] else stack[#stack + 1] = spacer(line_h) end
                stack[#stack + 1] = spacer(scale(2))
                stack[#stack + 1] = text(entry.meta, 12, { color = MUTED, width = metrics.slot_w - scale(6) })
                local target = box(stack, metrics.slot_w, metrics.cell_h)
                local cell = { entry = entry, target = target, cover_slot = cover_slot }
                row[#row + 1] = target
                cells[#cells + 1] = cell
                self.visible[entry.uid] = cell
            else
                row[#row + 1] = Widget:new{ dimen = Geom:new{ w = metrics.slot_w, h = metrics.cell_h } }
            end
        end
        grid[#grid + 1] = row
        if r < metrics.rows then grid[#grid + 1] = spacer(metrics.row_gap) end
        self.layout[r] = cells
    end
    return box(grid, width, height)
end

function BookGrid:_pages(width, height, first, last)
    local bar = HorizontalGroup:new{ align = "center" }
    local side = scale(70)
    local can_page = self.page_num > 1 or self.has_more
    local position = #self.item_table > 0 and string.format("%d–%d / %d 本", first, last, #self.item_table) or ""
    -- 翻页按钮只有 32 像素高，向上多给 10 像素命中区域（向下是分割线和底栏，不扩）。
    local slop = { u = scale(10), l = scale(6), r = scale(6) }
    if can_page then
        bar[1] = self:_button("previous", text("‹", 24, { color = self.page > 1 and BLACK or MUTED }),
            side, height, nil, slop)
    else
        bar[1] = HorizontalSpan:new{ width = side }
    end
    local label = text(position, 13, { color = MUTED })
    if self.page_num > 1 then
        -- 点页码可以直接跳页：藏书多时不必连续翻页。
        bar[2] = self:_button("jump", label, width - 2 * side, height, nil, { u = scale(10) })
    else
        bar[2] = box(label, width - 2 * side, height)
    end
    if can_page then
        local more = self.page == self.page_num and self.has_more
        local caption = more and "更多 ›" or "›"
        bar[3] = self:_button("next", text(caption, more and 14 or 24,
            { color = (self.page < self.page_num or more) and BLACK or MUTED }), side, height, nil, slop)
    end
    return box(bar, width, height)
end

function BookGrid:_dock(width, height)
    local tabs = {
        { "store", "store", "书城" }, { "shelf", "library", "书架" },
        { "recent", "clock", "最近" }, { "wifi", "wifi", self.wifi_on and "Wi-Fi" or "Wi-Fi 关" },
    }
    if self._grid_opts.on_audiobooks then
        table.insert(tabs, 4, { "audiobooks", "headphones", "有声书" })
    end
    local row = HorizontalGroup:new{ align = "center" }
    for i, tab in ipairs(tabs) do
        local slot = math.floor(i * width / #tabs) - math.floor((i - 1) * width / #tabs)
        local active = self.mode == tab[1]
        local line = strip(scale(23), scale(2), active and BLACK or PAPER)
        local body = VerticalGroup:new{
            align = "center", line, spacer(scale(5)),
            icon(tab[2], scale(23), tab[1] == "wifi" and not self.wifi_on),
            spacer(scale(4)), text(tab[3], 14, { bold = active, color = active and BLACK or MUTED }),
        }
        row[i] = self:_button(tab[1], body, slot, height, PAPER)
    end
    return row
end

-- 底栏上方的播放条：有声音在播放时常驻，点按回到播放器。
function BookGrid:_mini(width, height)
    local label = text("♪  " .. self.mini_player, 14, { bold = true, width = width - scale(40) })
    local body = HorizontalGroup:new{ align = "center", HorizontalSpan:new{ width = scale(20) }, label }
    return VerticalGroup:new{
        align = "center", strip(width, 1, DIVIDER),
        self:_button("mini_player", body, width, height - 1, PAPER, { u = scale(4) }),
    }
end

function BookGrid:setMiniPlayer(value)
    if value == "" then value = nil end
    if self.mini_player == value or self._closed then return false end
    self.mini_player = value
    self:updateItems(false)
    return true
end

function BookGrid:_cancelCovers()
    local job = self.cover_job
    self.cover_job = nil
    if job and job.handle then job.handle.cancel() end
end

function BookGrid:updateItems(notify)
    if notify ~= false then self:_cancelCovers() end
    if self[1] then self[1]:free() end
    self.targets = {}
    self.perpage = self.COLS * self.ROWS
    self.page_num = math.max(1, math.ceil(#self.item_table / self.perpage))
    self.page = math.max(1, math.min(self.page or 1, self.page_num))

    local width, height = self.dimen.w, self.dimen.h
    local heights = { top = scale(27), title = scale(57), meta = scale(34), dock = scale(63), pages = scale(32),
        mini = self.mini_player and scale(32) or 0,
        tabs = self._grid_opts.store_tabs and #self._grid_opts.store_tabs > 0 and scale(40) or 0 }
    self.top_gesture_height = heights.top + heights.title
    local gap = scale(6)
    local grid_height = height - heights.top - heights.title - heights.meta - heights.dock - heights.pages
        - heights.tabs - heights.mini - gap - 2
    local first = (self.page - 1) * self.perpage + 1
    local last = math.min(#self.item_table, first + self.perpage - 1)
    local body = VerticalGroup:new{
        align = "center",
        self:_header(width, heights), spacer(gap),
        self:_grid(width, grid_height, first), self:_pages(width, heights.pages, first, last),
    }
    if self.mini_player then body[#body + 1] = self:_mini(width, heights.mini) end
    body[#body + 1] = strip(width, 1, DIVIDER)
    body[#body + 1] = self:_dock(width, heights.dock)
    self[1] = FrameContainer:new{ bordersize = 0, padding = 0, background = WHITE, body }
    UIManager:setDirty(self, "ui", self.dimen)

    if notify ~= false and last >= first and self._grid_opts.on_page_changed then
        local page = self.page
        UIManager:nextTick(function()
            if not self._closed and self.page == page and self.item_table[first] then
                self._grid_opts.on_page_changed(page, first, last, self)
            end
        end)
    end
end

function BookGrid:init()
    self.dimen = Screen:getSize()
    self.mode = self.mode or "shelf"
    self.item_table = BookGrid.buildEntries(self._grid_opts.books, self._grid_opts)
    self.ges_events = {
        ShelfTap = { GestureRange:new{ ges = "tap", range = self.dimen } },
        ShelfHold = { GestureRange:new{ ges = "hold", range = self.dimen } },
        Swipe = { GestureRange:new{ ges = "swipe", range = self.dimen } },
    }
    self.key_events.Close = { { "Back" } }
    self:updateItems()
end

function BookGrid:onSetDimensions(dimen)
    if not dimen or (dimen.w == self.dimen.w and dimen.h == self.dimen.h) then return end
    self.dimen.w, self.dimen.h = dimen.w, dimen.h
    self:updateItems()
end

function BookGrid:goToPage(page)
    if page > self.page_num and self.has_more and self._grid_opts.on_more then
        self._grid_opts.on_more()
        return true
    end
    local target = math.max(1, math.min(page, self.page_num))
    if target == self.page then return false end
    self.page = target
    self:updateItems()
    return true
end

function BookGrid:showPageJump()
    if self.page_num <= 1 then return end
    local InputDialog = require("ui/widget/inputdialog")
    local dialog
    dialog = InputDialog:new{
        title = string.format("跳到第几页（1–%d）", self.page_num),
        input = tostring(self.page), input_type = "number",
        buttons = {{
            { text = "取消", callback = function() UIManager:close(dialog) end },
            { text = "跳转", is_enter_default = true, callback = function()
                local target = tonumber(dialog:getInputText())
                UIManager:close(dialog)
                if target then self:goToPage(math.min(self.page_num, math.floor(target))) end
            end },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
    return dialog
end

function BookGrid:activate(key)
    if key == "controls" then self:showControlCenter(); return true end
    if key == "jump" then self:showPageJump(); return true end
    if key == "previous" then self:goToPage(self.page - 1); return true end
    if key == "next" then self:goToPage(self.page + 1); return true end
    local callback = self._grid_opts["on_" .. key]
    if callback then callback() end
    return true
end

function BookGrid:onShelfTap(_, gesture)
    for _, target in ipairs(self.targets) do
        if hit(target.widget, gesture.pos, target.slop) then return self:activate(target.key) end
    end
    for _, row in ipairs(self.layout) do
        for _, cell in ipairs(row) do
            if hit(cell.target, gesture.pos) then cell.entry.on_tap(); return true end
        end
    end
    return true
end

function BookGrid:onShelfHold(_, gesture)
    for _, row in ipairs(self.layout) do
        for _, cell in ipairs(row) do
            if hit(cell.target, gesture.pos) then cell.entry.on_hold(); return true end
        end
    end
    return true
end

function BookGrid:onSwipe(_, gesture)
    local direction = gesture.direction
    if direction == "south" and gesture.pos.y <= self.top_gesture_height then
        self:showControlCenter()
    elseif direction == "west" or direction == "north" then
        self:goToPage(self.page + 1)
    elseif direction == "east" or direction == "south" then
        self:goToPage(self.page - 1)
    end
    return true
end

function BookGrid:showControlCenter()
    local opts = self._grid_opts
    local ok, panel = pcall(function()
        return require("unified.ui.control_center").show{
            on_actions = opts.on_actions, on_settings = opts.on_settings,
            on_bluetooth = opts.on_bluetooth, on_audiobooks = opts.on_audiobooks,
            on_exit = opts.on_exit,
            actions_label = opts.actions_label,
        }
    end)
    if ok then return panel end
    logger.warn("[unified_ui] cannot open control center:", tostring(panel))
    return self:activate("actions")
end

function BookGrid:onClose()
    if self._grid_opts.on_back then return self:activate("back") end
    if self._grid_opts.keep_home then return true end
    UIManager:close(self)
    return true
end

function BookGrid:onCloseWidget()
    self._closed = true
    self:_cancelCovers()
    if self._grid_opts.on_close then
        local callback = self._grid_opts.on_close
        self._grid_opts.on_close = nil
        callback()
    end
end

function BookGrid:setBooks(books, state, reset)
    self.item_table = BookGrid.buildEntries(books, self._grid_opts)
    for key, value in pairs(state or {}) do self[key] = value end
    if reset then self.page = 1 end
    self:updateItems()
end

function BookGrid:setWifi(on)
    if self.wifi_on == on or self._closed then return end
    self.wifi_on = on
    self:updateItems(false)
end

function BookGrid:updateCover(uid, path)
    if self._closed or not path then return false end
    local cell = self.visible[uid]
    if not cell or cell.entry.cover_path == path then return false end
    cell.entry.cover_path = path
    cell.entry.book.cover_path = path
    local old = cell.cover_slot[1]
    cell.cover_slot[1] = makeCover(cell.entry, self._grid_metrics)
    if old.dimen then UIManager:setDirty(self, "ui", old.dimen) end
    old:free()
    return true
end

function BookGrid.show(opts)
    local grid = BookGrid:new{
        title = opts.title or "PotatoReader", _grid_opts = opts,
        mode = opts.mode, subtitle = opts.subtitle, meta = opts.meta, empty_text = opts.empty_text,
        wifi_on = opts.wifi_on, store_tab = opts.store_tab, mini_player = opts.mini_player,
    }
    UIManager:show(grid)
    return grid
end

return BookGrid
