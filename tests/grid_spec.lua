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
local VerticalGroup = widget_class(Base)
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
    ["ui/widget/container/inputcontainer"] = InputContainer,
    ["ui/widget/textwidget"] = widget_class(Base),
    ["ui/widget/verticalgroup"] = VerticalGroup,
    ["ui/widget/verticalspan"] = widget_class(Base),
    ["ui/widget/widget"] = widget_class(Base),
}
for name, module in pairs(stubs) do package.preload[name] = function() return module end end

package.loaded["unified.ui.book_grid"] = nil
local BookGrid = require("unified.ui.book_grid")
local metrics = BookGrid.metrics(600, 700)
eq(metrics.cols, 3)
eq(metrics.rows, 2)
eq(metrics.perpage, 6)
check(metrics.cover_w <= metrics.slot_w)
check(metrics.cover_h < metrics.cell_h)

local books = {}
for i = 1, 8 do
    books[i] = Models.book({ id = "fanqie", name = "西红柿" }, {
        id = i, title = "书" .. i, total_chapters = 100, read_chapters = i,
        read_timestamp = i, cache_count = i % 2,
    })
end
local selected, held = nil, nil
local page_calls = 0
local audiobooks_opened = 0
local grid = BookGrid.show{
    books = books,
    on_select = function(book) selected = book end,
    on_hold = function(book) held = book end,
    on_audiobooks = function() audiobooks_opened = audiobooks_opened + 1 end,
    on_page_changed = function() page_calls = page_calls + 1 end,
}
eq(grid.perpage, 6)
eq(grid.page_num, 2)
eq(#grid.layout, 2)
eq(#grid.layout[1], 3)
eq(#grid.layout[2], 3)
eq(#grid.item_table, 8)
local audiobook_target
for _, target in ipairs(grid.targets) do
    if target.key == "audiobooks" then audiobook_target = target end
end
check(audiobook_target ~= nil)
grid:activate(audiobook_target.key)
eq(audiobooks_opened, 1)
contains(grid.item_table[1].meta, "1/100 章")
contains(grid.item_table[1].meta, "1/100 章")
contains(grid.item_table[1].meta, "缓存 1 章")
grid.item_table[2].on_tap()
eq(selected.uid, "fanqie:2")
grid.item_table[3].on_hold()
eq(held.uid, "fanqie:3")

grid:onSwipe(nil, { direction = "north", pos = { y = 200 } })
eq(grid.page, 2)
eq(grid.item_table[7].idx, 7)
eq(#grid.layout[1], 2)
eq(#grid.layout[2], 0)
local before_page_calls = page_calls
check(grid:updateCover("fanqie:7", "/tmp/cover.jpg"))
eq(grid.item_table[7].cover_path, "/tmp/cover.jpg")
eq(books[7].cover_path, "/tmp/cover.jpg")
eq(page_calls, before_page_calls, "cover update must not retrigger page loading")
eq(grid:updateCover("missing", "/tmp/none.jpg"), false)

grid:onSetDimensions(Geom:new{ w = 800, h = 600 })
eq(grid.dimen.w, 800)
eq(grid.dimen.h, 600)
eq(grid.page, 2)
eq(grid.item_table[7].idx, 7)

grid:setBooks({ books[1], books[2] })
eq(#grid.item_table, 2)
eq(grid.page, 1)
eq(grid.page_num, 1)

local actions = 0
grid._grid_opts.on_actions = function() actions = actions + 1 end
grid:activate("actions")
eq(actions, 1)
local controls_opened = 0
grid.showControlCenter = function() controls_opened = controls_opened + 1 end
grid:onSwipe(nil, { direction = "south", pos = { y = 8 } })
eq(controls_opened, 1)
grid:onSwipe(nil, { direction = "south", pos = { y = 180 } })
eq(controls_opened, 1)
local closes = 0
local cancelled = 0
grid.cover_job = { handle = { cancel = function() cancelled = cancelled + 1 end } }
grid._grid_opts.on_close = function() closes = closes + 1 end
grid:onCloseWidget()
eq(cancelled, 1)
eq(grid.cover_job, nil)
eq(closes, 1)
eq(grid._closed, true)
eq(grid:updateCover("fanqie:1", "/tmp/closed.jpg"), false)
grid:onCloseWidget()
eq(closes, 1)

-- 同一网格按书城能力绘制标签和切换入口。
local sources_selected = 0
local store = BookGrid.show{
    mode = "store", store_tab = "featured", books = books,
    store_tabs = { { key = "featured", label = "为你推荐" } },
    on_sources = function() sources_selected = sources_selected + 1 end,
    on_search = function() end,
}
local store_targets = {}
for _, target in ipairs(store.targets) do store_targets[target.key] = true end
check(store_targets.featured)
check(store_targets.search)
check(store_targets.sources)
check(not store_targets.rank)
check(not store_targets.category)
store:activate("sources")
eq(sources_selected, 1)

local grid_file = assert(io.open(UNIFIED_ROOT .. "/unified/ui/book_grid.lua", "r"))
local grid_source = grid_file:read("*a")
grid_file:close()
check(not grid_source:find('require("fanqie.', 1, true), "grid must not depend on a content source")

-- Render the real page with the player controls on a Basic 3 size screen.
package.loaded["ui/widget/container/leftcontainer"]=Base
package.loaded["ui/widget/textboxwidget"]=Base
local Page=require("unified.ui.page")
local seek,play
local audio=Page.show{title="听书",subtitle="正在播放",rows={
    {label="示例章节",subtitle="第一章"},
    {left="00:10",right="02:00",duration=120,position=10,seek=function(value) seek=value end},
    {controls={{label="上一段"},{label="暂停",callback=function() play=true end},{label="下一段"}}},
}}
eq(audio.pages,1)
eq(#audio.targets,3)
local bar=audio.targets[2]
function audio.elapsed_label:setText(text) self.text=text end
audio:updateElapsed(45,"00:45")
eq(audio.elapsed_label.text,"00:45")
eq(audio.seek_slider.value,45)
bar.box.dimen.x=86
bar.box.dimen.y=100
bar.callback({x=300})
eq(seek,60)
audio.targets[3].callback()
check(play)
local follow=Page.show{title="边看边听",transcript=string.rep("原文。",72),rows={
    audio.rows[2],audio.rows[3],{controls={{label="停止播放",callback=function() end}}},
}}
eq(follow.pages,1)
eq(follow.per_page,3)
eq(#follow.targets,4)
