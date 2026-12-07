local InputDialog = require("ui/widget/inputdialog")
local UIManager = require("ui/uimanager")
local BookGrid = require("unified.ui.book_grid")
local Page = require("unified.ui.page")

local Store = {}
Store.__index = Store

function Store:state()
    local label = self.tab == "rank" and "西红柿巅峰榜" or self.tab == "search" and "搜索 · " .. self.query
        or self.category and self.category.name or "推荐榜"
    return {
        mode = "store", store_tab = self.tab, subtitle = self.source.name .. " · " .. label,
        meta = self.error and "加载失败，可点刷新重试" or label,
        empty_text = self.loading and "正在加载书城…" or self.error or "这里还没有书籍",
        loading = self.loading, has_more = self.next_offset ~= nil,
    }
end

function Store:load(append)
    if append and (self.loading or not self.next_offset) then return end
    local tab = self.tab
    local options = { query = self.query, category = self.category, offset = append and self.next_offset or 0 }
    self.serial = self.serial + 1
    local serial = self.serial
    self.loading, self.error = true, nil
    self.view:setBooks(self.books, self:state(), not append)
    self.controller:runSource("unified_store", function()
        return self.source:fetchStore(tab, options)
    end, function(ok, result, err)
        if self.closed or serial ~= self.serial then return end
        self.loading = false
        if not ok or type(result) ~= "table" then
            self.error = tostring(err or result or "暂时无法加载")
            self.view:setBooks(self.books, self:state())
            return
        end
        if not append then self.books = {} end
        local seen = {}
        for _, book in ipairs(self.books) do seen[book.uid] = true end
        local previous_count = #self.books
        for _, book in ipairs(result.books or {}) do
            if not seen[book.uid] then
                seen[book.uid] = true
                self.books[#self.books + 1] = book
            end
        end
        self.next_offset = #self.books > previous_count and result.next_offset or nil
        self.view:setBooks(self.books, self:state(), not append)
        if append and #self.books > previous_count then
            self.view:goToPage(math.floor(previous_count / self.view.perpage) + 1)
        end
    end)
end

function Store:switch(tab, query, category)
    self.tab, self.query, self.category = tab, query, category
    self.books, self.next_offset = {}, nil
    self:load()
end

function Store:search()
    local dialog
    dialog = InputDialog:new{
        title = "搜索书城", input = self.query or "", input_hint = "输入书名或作者",
        buttons = {{
            { text = "返回", callback = function() UIManager:close(dialog) end },
            { text = "搜索", is_enter_default = true, callback = function()
                local query = (dialog:getInputText() or ""):match("^%s*(.-)%s*$")
                UIManager:close(dialog)
                if query ~= "" then self:switch("search", query) else self:switch("featured") end
            end },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function Store:categories(audience)
    local male = audience == "male"
    local other = male and "female" or "male"
    local page
    page = Page.show{
        title = "书城分类", subtitle = male and "男频" or "女频",
        action_label = male and "女频" or "男频",
        empty_text = "正在加载分类…",
        on_action = function() page:onClose(); self:categories(other) end,
    }
    self.controller:runSource("unified_categories", function() return self.source:fetchCategories(audience) end,
        function(ok, categories, err)
            if page.closed then return end
            local rows = {}
            if ok and type(categories) == "table" then
                for _, category in ipairs(categories) do
                    local current = category
                    rows[#rows + 1] = { label = current.name, callback = function()
                        page:onClose()
                        self:switch("category", nil, current)
                    end }
                end
                page.empty_text = "暂无分类"
            else
                page.empty_text = tostring(err or categories or "无法获取分类")
                rows[1] = { label = "重试", callback = function() page:onClose(); self:categories(audience) end }
            end
            page:update(rows, 1)
        end)
end

function Store:close()
    if self.view and not self.closed then UIManager:close(self.view) end
end

function Store.show(controller, source)
    local self = setmetatable({ controller = controller, source = source, tab = "featured", books = {}, serial = 0 }, Store)
    local opts = self:state()
    opts.title = source.name .. "书城"
    opts.books = self.books
    opts.wifi_on = controller.view and controller.view.wifi_on
    opts.book_meta = function(book)
        if book.category and book.category ~= "" then return book.author .. " · " .. book.category end
        return book.author
    end
    opts.on_select = function(book) controller:showBook(book, true) end
    opts.on_hold = opts.on_select
    opts.on_back = function() self:close() end
    opts.on_actions = function() self:search() end
    opts.on_settings = function() controller:showGlobalSettings() end
    opts.on_refresh = function() self:load() end
    opts.on_search = function() self:search() end
    opts.on_store = function() self:switch("featured") end
    opts.on_featured = opts.on_store
    opts.on_rank = function() self:switch("rank") end
    opts.on_categories = function() self:categories("male") end
    opts.on_wifi = function() controller:toggleWifi() end
    opts.on_more = function() self:load(true) end
    opts.on_shelf = function() self:close(); controller:setMode("shelf") end
    opts.on_recent = function() self:close(); controller:setMode("recent") end
    opts.on_page_changed = function(_, first, last, view) controller:_loadPageCovers(view, first, last) end
    opts.on_close = function()
        self.closed = true
        if controller.store == self then controller.store = nil end
    end
    self.view = BookGrid.show(opts)
    controller.store = self
    self:load()
    return self
end

return Store
