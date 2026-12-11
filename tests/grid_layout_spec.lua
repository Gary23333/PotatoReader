-- 书架网格的版式：更新角标、进度条、两行书名、页码跳转和扩大的点击区域。
local UIManager = install_common_stubs()
local Models = require("unified.models")

local Geom = {}
function Geom:new(opts)
    opts = opts or {}
    opts.copy = function(self) return Geom:new{ w = self.w, h = self.h, x = self.x, y = self.y } end
    opts.combine = function(self) return self end
    opts.contains = function(self, pos)
        return pos.x >= self.x and pos.x < self.x + self.w and pos.y >= self.y and pos.y < self.y + self.h
    end
    return opts
end
local Base = widget_class()
function Base:free() end

-- 文字宽度按每个字符 10 像素计，让两行书名的拆分可以确定地验证。
local TextWidget = widget_class(Base)
function TextWidget:getSize()
    local chars = 0
    for _ in tostring(self.text):gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars = chars + 1 end
    local width = chars * 10
    if self.max_width and width > self.max_width then width = self.max_width end
    return { w = width, h = 18 }
end

local InputDialog = widget_class(Base)
function InputDialog:getInputText() return self.input end
function InputDialog:onShowKeyboard() self.keyboard = true end

local InputContainer = widget_class(Base)
InputContainer.key_events = {}
local stubs = {
    ["device"] = { screen = {
        scaleBySize = function(_, value) return value end,
        getSize = function() return Geom:new{ x = 0, y = 0, w = 600, h = 800 } end,
    } },
    ["ui/font"] = { getFace = function() return {} end },
    ["ui/geometry"] = Geom,
    ["ui/gesturerange"] = widget_class(),
    ["ffi/blitbuffer"] = {
        COLOR_BLACK = "black", COLOR_WHITE = "white", COLOR_GRAY_3 = "gray3",
        COLOR_GRAY_7 = "gray7", COLOR_GRAY_B = "grayB", COLOR_GRAY_E = "grayE",
    },
    ["ui/widget/container/centercontainer"] = widget_class(Base),
    ["ui/widget/container/framecontainer"] = widget_class(Base),
    ["ui/widget/horizontalgroup"] = widget_class(Base),
    ["ui/widget/horizontalspan"] = widget_class(Base),
    ["ui/widget/imagewidget"] = widget_class(Base),
    ["ui/widget/overlapgroup"] = widget_class(Base),
    ["ui/widget/inputdialog"] = InputDialog,
    ["ui/widget/container/inputcontainer"] = InputContainer,
    ["ui/widget/textwidget"] = TextWidget,
    ["ui/widget/verticalgroup"] = widget_class(Base),
    ["ui/widget/verticalspan"] = widget_class(Base),
    ["ui/widget/widget"] = widget_class(Base),
}
for name, module in pairs(stubs) do package.preload[name] = function() return module end end
local BookGrid = require("unified.ui.book_grid")

local source = { id = "fanqie", name = "西红柿" }
local function book(id, fields)
    fields = fields or {}
    fields.id, fields.title = id, fields.title or ("书" .. id)
    return Models.book(source, fields)
end

-- 进度与阅读记录。
eq(Models.progressFraction(book(1, { total_chapters = 100, read_chapters = 25 })), 0.25)
eq(Models.progressFraction(book(2, { total_chapters = 100, read_chapters = 0 })), nil)
eq(Models.progressFraction(book(3, { progress = 0.4 })), 0.4)
eq(Models.progressFraction(book(4, { total_chapters = 10, read_chapters = 99 })), 1)
eq(Models.progressFraction(nil), nil)
eq(Models.hasReadingHistory(book(5, { read_chapters = 3 })), true)
eq(Models.hasReadingHistory(book(6, { read_timestamp = 5 })), true)
eq(Models.hasReadingHistory(book(7)), false)

-- 只有「作者更新晚于上次阅读」的连载书带角标，完结与断更不带。
local updated = book(10, { last_chapter_update_time = 200, read_timestamp = 100, creation_status = 1 })
local finished = book(11, { last_chapter_update_time = 200, read_timestamp = 100, creation_status = 0 })
local stopped = book(12, { last_chapter_update_time = 200, read_timestamp = 100, update_stop = 1 })
local unread = book(13, { last_chapter_update_time = 200 })
local entries = BookGrid.buildEntries({ updated, finished, stopped, unread }, {})
eq(entries[1].badge, "更新")
eq(entries[2].badge, nil)
eq(entries[3].badge, nil)
eq(entries[4].badge, nil)
-- 书城条目（带 book_meta）没有阅读状态，不画角标和进度。
local store_entries = BookGrid.buildEntries({ updated }, { book_meta = function() return "作者" end })
eq(store_entries[1].badge, nil)
eq(store_entries[1].fraction, nil)

-- 书名：短的一行，长的最多两行，同一格里进度说明的位置保持一致。
local short = book(20, { title = "短书名", total_chapters = 100, read_chapters = 25 })
local long = book(21, { title = string.rep("很长的书名", 6), last_chapter_update_time = 9, read_timestamp = 1 })
local grid = BookGrid.show{ books = { short, long }, on_select = function() end }
local metrics = grid._grid_metrics
local function stackOf(uid)
    local cell = grid.visible[uid]
    return cell.target[1][1] -- FrameContainer -> CenterContainer -> VerticalGroup
end
local short_stack, long_stack = stackOf("fanqie:20"), stackOf("fanqie:21")
eq(short_stack[5].text, "短书名")
eq(short_stack[6].dimen, nil)           -- 第二行位置只是占位
eq(#short_stack, #long_stack)           -- 两种书名的布局层数一致
local limit = grid.visible["fanqie:20"].target[1].dimen.w - 6
eq(#long_stack[5].text > 0, true)
eq(long_stack[5].text .. long_stack[6].text, string.rep("很长的书名", 6))
check(long_stack[5]:getSize().w <= limit)

-- 进度条：25% 的已读部分为黑色，其余为浅色。没有进度只占位。
local bar = short_stack[3]
local width = metrics.cover_w + 2
local filled = math.floor(width * 0.25 + 0.5)
eq(bar[1][1].dimen.w, filled)
eq(bar[1].background, "black")
eq(bar[2][1].dimen.w, width - filled)
eq(long_stack[3][1], nil)               -- 无进度：占位，不是进度条

-- 角标：叠在封面右上角。
local badge_cover = grid.visible["fanqie:21"].cover_slot[1]
eq(badge_cover[2][1].text, "更新")
eq(badge_cover[2].overlap_align, "right")
eq(grid.visible["fanqie:20"].cover_slot[1][2], nil)

-- 页码跳转。
local many = {}
for i = 1, 14 do many[i] = book(100 + i) end
local paged = BookGrid.show{ books = many }
eq(paged.page_num, 3)
local jump
for _, target in ipairs(paged.targets) do if target.key == "jump" then jump = target end end
check(jump ~= nil, "页码应是可点按的")
paged:activate("jump")
local dialog = _G.last_shown
eq(dialog.input_type, "number")
contains(dialog.title, "1–3")
eq(dialog.keyboard, true)
dialog.input = "3"
dialog.buttons[1][2].callback()
eq(paged.page, 3)
paged:activate("jump")
_G.last_shown.input = "99"
_G.last_shown.buttons[1][2].callback()
eq(paged.page, 3, "超过总页数时停在最后一页")
paged:activate("jump")
_G.last_shown.input = "0"
_G.last_shown.buttons[1][2].callback()
eq(paged.page, 1)
paged:activate("jump")
_G.last_shown.input = "abc"
_G.last_shown.buttons[1][2].callback()
eq(paged.page, 1, "非数字输入不改变页码")
-- 只有一页时页码不是按钮。
local single = BookGrid.show{ books = { short } }
for _, target in ipairs(single.targets) do check(target.key ~= "jump") end

-- 排序和翻页按钮的点击区域比显示的更大。
local sorted = 0
local tall = BookGrid.show{ books = many, on_sort = function() sorted = sorted + 1 end }
local sort_target, previous_target
for _, target in ipairs(tall.targets) do
    if target.key == "sort" then sort_target = target end
    if target.key == "previous" then previous_target = target end
end
check(sort_target and sort_target.slop and previous_target and previous_target.slop)
sort_target.widget.dimen = Geom:new{ x = 503, y = 100, w = 76, h = 34 }
tall:onShelfTap(nil, { pos = { x = 40, y = 120 } })   -- 在「最近阅读 · 倒序」文字上
eq(sorted, 1)
tall:onShelfTap(nil, { pos = { x = 540, y = 96 } })   -- 按钮上沿外 4 像素
eq(sorted, 2)
tall:onShelfTap(nil, { pos = { x = 540, y = 80 } })   -- 太远
eq(sorted, 2)

-- 常驻播放条：有声音在播放时出现在底栏上方，格子高度相应收缩。
local mini_opened = 0
local mini = BookGrid.show{ books = { short }, on_mini_player = function() mini_opened = mini_opened + 1 end }
local function hasTarget(view, key)
    for _, target in ipairs(view.targets) do if target.key == key then return target end end
end
check(not hasTarget(mini, "mini_player"))
local full_cover_h = mini._grid_metrics.cover_h
eq(mini:setMiniPlayer("正在播放 · 第一段"), true)
local bar_target = hasTarget(mini, "mini_player")
check(bar_target ~= nil, "播放条是可点按的")
check(bar_target.slop ~= nil)
check(mini._grid_metrics.cover_h < full_cover_h, "播放条占用的高度要从封面区扣除")
mini:activate("mini_player")
eq(mini_opened, 1)
eq(mini:setMiniPlayer("正在播放 · 第一段"), false, "相同内容不重绘")
eq(mini:setMiniPlayer(nil), true)
check(not hasTarget(mini, "mini_player"))
eq(mini._grid_metrics.cover_h, full_cover_h)
eq(mini:setMiniPlayer(""), false)
local started = BookGrid.show{ books = { short }, mini_player = "已暂停 · 第二段" }
check(hasTarget(started, "mini_player"))

-- 置顶的书封面左上角有「顶」，与右上角的「更新」可以同时出现。
local pinned_book = book(40, { title = "置顶书", last_chapter_update_time = 9, read_timestamp = 1 })
pinned_book.pinned = true
local plain_book = book(41, { title = "普通书" })
local pin_entries = BookGrid.buildEntries({ pinned_book, plain_book }, {})
eq(pin_entries[1].pin, true)
eq(pin_entries[2].pin, nil)
local pin_grid = BookGrid.show{ books = { pinned_book, plain_book } }
local pin_cover = pin_grid.visible["fanqie:40"].cover_slot[1]
eq(pin_cover[2].text, nil)
local labels = {}
for i = 2, #pin_cover do labels[#labels + 1] = pin_cover[i][1].text end
eq(table.concat(labels, "|"), "更新|顶")
eq(pin_cover[2].overlap_align, "right")
eq(pin_cover[3].overlap_align, nil)
eq(pin_grid.visible["fanqie:41"].cover_slot[1][2], nil)
-- 书城里的书不显示置顶。
eq(BookGrid.buildEntries({ pinned_book }, { book_meta = function() return "" end })[1].pin, nil)
