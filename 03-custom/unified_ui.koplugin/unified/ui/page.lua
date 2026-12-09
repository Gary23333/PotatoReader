-- 共用的全屏页面，用于书籍详情、章节和项目内的设置。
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
local LeftContainer = require("ui/widget/container/leftcontainer")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")

local Screen = Device.screen
local ICON_DIR = debug.getinfo(1, "S").source:match("^@(.*)/page%.lua$") .. "/icons"
local WHITE, BLACK = Blitbuffer.COLOR_WHITE, Blitbuffer.COLOR_BLACK
local GRAY, PAPER = Blitbuffer.COLOR_GRAY_5, Blitbuffer.COLOR_GRAY_E

local Page = InputContainer:extend{ covers_fullscreen = true, stop_events_propagation = true }

local function scale(value)
    return math.max(1, math.floor(Screen:scaleBySize(value) + 0.5))
end

local function label(value, size, width, muted, bold)
    return TextWidget:new{
        text = value or "", face = Font:getFace("smallinfofont", size),
        max_width = width, fgcolor = muted and GRAY or BLACK, bold = bold,
    }
end

local function blank(w, h)
    return Widget:new{ dimen = Geom:new{ w = w, h = h } }
end

local function gap(h)
    return VerticalSpan:new{ width = scale(h) }
end

local function frame(widget, w, h, bg, left)
    local layout = left and LeftContainer or CenterContainer
    return FrameContainer:new{
        padding = 0, bordersize = 0, background = bg,
        layout:new{ dimen = Geom:new{ w = w, h = h }, widget },
    }
end

local function line(w)
    return frame(blank(w, 1), w, 1, PAPER)
end

function Page:_target(callback, box, with_position)
    if callback then self.targets[#self.targets + 1] = { callback = callback, box = box, with_position = with_position } end
    return box
end

function Page:_header(w)
    local h, side = scale(64), scale(90)
    local title = VerticalGroup:new{
        align = "center", label(self.title, 23, w - 2 * side, false, true),
        gap(4), label(self.subtitle, 14, w - 2 * side, true),
    }
    local heading = HorizontalGroup:new{
        align = "center",
        self:_target(function() self:onClose() end, frame(label("‹  返回", 17, side, false, true), side, h)),
        frame(title, w - 2 * side, h),
        self:_target(self.on_action, frame(label(self.action_label, 16, side), side, h)),
    }
    return heading, h
end

function Page:_hero(w, available)
    local hero = self.hero
    local cover_w = math.min(scale(110), math.floor(w / 4))
    local cover_h = math.floor(cover_w * 1.4)
    local pad = scale(19)
    local cover
    if hero.cover_path then
        cover = ImageWidget:new{
            file = hero.cover_path, width = cover_w, height = cover_h, scale_factor = 0, file_do_cache = true,
        }
    else
        cover = label(hero.source_name, 15, cover_w - scale(8), true)
    end
    local cover_box = frame(cover, cover_w, cover_h, PAPER)
    local text_w = w - cover_w - 2 * pad - scale(16)
    local title = TextBoxWidget:new{
        text = hero.title, width = text_w, height = scale(70), face = Font:getFace("smallinfofont", 23),
        bold = true,
    }
    local text_stack = VerticalGroup:new{
        align = "left", title,
        label(hero.author, 17, text_w, true), gap(9),
        label(hero.meta, 15, text_w, true),
    }
    local hero_row = HorizontalGroup:new{
        align = "center", HorizontalSpan:new{ width = pad }, cover_box,
        HorizontalSpan:new{ width = scale(16) }, text_stack,
    }
    local blocks = VerticalGroup:new{ align = "center", gap(16), hero_row, gap(14) }
    local rows_height = (#(self.rows or {})) * scale(52)
    local text_height = math.min(scale(205), available - cover_h - rows_height - scale(55))
    if hero.description and hero.description ~= "" and text_height >= scale(40) then
        blocks[#blocks + 1] = TextBoxWidget:new{
            text = hero.description, width = w - 2 * pad, height = text_height,
            face = Font:getFace("smallinfofont", 17), fgcolor = GRAY,
        }
        blocks[#blocks + 1] = gap(12)
    end
    return blocks
end

function Page:_row(row, w, h)
    if row.controls then
        local group = HorizontalGroup:new{ align = "center" }
        for i, control in ipairs(row.controls) do
            local width = math.floor(i*w/#row.controls) - math.floor((i-1)*w/#row.controls)
            local inset = scale(4)
            local caption = label(control.label, 17, width-scale(12), not control.callback, control.primary)
            if control.primary then caption.fgcolor = WHITE end
            local button = FrameContainer:new{
                padding = 0, bordersize = 1, radius = scale(4),
                color = control.callback and BLACK or PAPER, background = control.primary and BLACK or WHITE,
                CenterContainer:new{ dimen=Geom:new{w=width-2*inset-2,h=h-2*inset-2},caption },
            }
            group[i] = self:_target(control.callback, frame(button,width,h,WHITE))
        end
        return group
    end
    if row.seek then
        local side = scale(86)
        local slider = require("unified.ui.slider"):new{
            dimen = Geom:new{w=w-2*side, h=h}, minimum=0, maximum=math.max(1, row.duration),
            value=row.position, knob_size=6,
        }
        local elapsed = label(row.left, 14, side, true)
        self.seek_slider, self.elapsed_label = slider, elapsed
        return HorizontalGroup:new{align="center",
            frame(elapsed, side, h),
            self:_target(function(pos) if row.duration > 0 then row.seek(slider:valueAt(pos.x)) end end, slider, true),
            frame(label(row.right, 14, side, true), side, h),
        }
    end
    local pad, hint_width = scale(19), row.hint and math.floor(w / 4) or scale(24)
    local icon_width = row.icon and scale(39) or 0
    local text_w = w - 2 * pad - hint_width - scale(10) - icon_width
    local title = label(row.label, 18, text_w, row.disabled, row.primary or row.active)
    local lines = VerticalGroup:new{ align = "left", title }
    if row.subtitle and row.subtitle ~= "" then
        lines[#lines + 1] = gap(4)
        lines[#lines + 1] = label(row.subtitle, 13, text_w, true)
    end
    local content = HorizontalGroup:new{align="center",HorizontalSpan:new{width=pad}}
    if row.icon then
        content[#content+1] = frame(ImageWidget:new{file=ICON_DIR.."/"..row.icon..".svg",
            width=scale(23),height=scale(23),alpha=true},icon_width,h,nil,true)
    end
    content[#content+1] = frame(lines,text_w,h,nil,true)
    content[#content+1] = HorizontalSpan:new{width=scale(10)}
    content[#content+1] = frame(label(row.hint or (row.callback and "›"),15,hint_width,true),hint_width,h)
    return self:_target(row.disabled ~= true and row.callback, frame(content, w, h, row.active and PAPER))
end

function Page:_welcome(w, h)
    local compact = h < scale(530)
    local width = math.min(w - 2 * scale(28), scale(492))
    local icon_size = scale(compact and 30 or 43)
    local badge_size = scale(compact and 46 or 68)
    local badge = FrameContainer:new{
        padding = 0, bordersize = 0, radius = math.floor(badge_size / 2), background = PAPER,
        CenterContainer:new{
            dimen = Geom:new{ w = badge_size, h = badge_size },
            ImageWidget:new{ file = ICON_DIR .. "/library.svg", width = icon_size, height = icon_size, alpha = true },
        },
    }
    local stack = VerticalGroup:new{
        align = "center",
        badge, gap(compact and 8 or 18),
        label(self.title, compact and 33 or 42, width, false, true),
        gap(compact and 18 or 32),
    }
    for _, row in ipairs(self.rows) do
        if row.secondary then
            stack[#stack + 1] = gap(compact and 4 or 12)
            stack[#stack + 1] = self:_target(row.callback,
                frame(label(row.label, 17, width, true, true), width, scale(compact and 38 or 48)))
        else
            local height, pad = scale(compact and 56 or 66), scale(21)
            local hint_width = scale(92)
            local text_width = width - 2 * pad - hint_width - 2
            local content = HorizontalGroup:new{
                align = "center",
                HorizontalSpan:new{ width = pad },
                frame(label(row.label, 25, text_width, false, true), text_width, height, nil, true),
                frame(label(row.hint, 16, hint_width, true), hint_width, height),
                HorizontalSpan:new{ width = pad },
            }
            local card = FrameContainer:new{
                padding = 0, bordersize = 1, color = Blitbuffer.COLOR_GRAY_C,
                radius = scale(11), background = WHITE,
                content,
            }
            stack[#stack + 1] = self:_target(row.callback, card)
            stack[#stack + 1] = gap(compact and 8 or 13)
        end
    end
    self[1] = frame(stack, w, h, WHITE)
end

function Page:updateElapsed(value, text)
    if not self.seek_slider or self.seek_slider.value==value then return end
    self.seek_slider.value=value
    self.elapsed_label:setText(text)
    local bar=self.seek_slider.dimen
    if bar.y then UIManager:setDirty(self,"ui",Geom:new{x=0,y=bar.y,w=self.dimen.w,h=bar.h}) end
end

function Page:update(rows, page)
    self.seek_slider,self.elapsed_label=nil,nil
    if rows then self.rows = rows end
    if self[1] then self[1]:free() end
    self.targets = {}
    local w, h = self.dimen.w, self.dimen.h
    if self.layout == "welcome" then
        self.page, self.pages = 1, 1
        self:_welcome(w, h)
        UIManager:setDirty(self, "ui", self.dimen)
        return
    end
    local header, header_h = self:_header(w)
    local stack = VerticalGroup:new{ align = "center", header, line(w) }
    local body_h = h - header_h - 1 - scale(49)
    if self.hero then
        local hero = self:_hero(w, body_h)
        stack[#stack + 1] = hero
        body_h = body_h - hero:getSize().h
    end
    local row_h = scale(self.hero and 51 or 54)
    if self.transcript then
        local pad = scale(24)
        local area = math.max(1, body_h - 3*(row_h+1) - 1)
        local text = self.transcript:gsub("%s*\n%s*", "　")
        local size = 22
        while size > 13 and math.floor((w-2*pad)/scale(size+1))*math.floor((area-scale(24))/scale(size*1.5)) < 230 do
            size=size-1
        end
        local body=TextBoxWidget:new{ text=text, width=w-2*pad, face=Font:getFace("smallinfofont",size),
            fgcolor=BLACK, alignment="left", height=area-scale(12) }
        stack[#stack+1]=frame(body,w,area,WHITE)
        stack[#stack+1]=line(w)
        body_h=body_h-area-1
    end
    local per_page = math.max(1, math.floor(body_h / (row_h + 1)))
    self.per_page = per_page
    local count = self.row_count or #self.rows
    self.pages = math.max(1, math.ceil(count / per_page))
    self.page = math.max(1, math.min(page or self.page or 1, self.pages))
    local shown = math.min(per_page, count - (self.page - 1) * per_page)
    for i = 1, shown do
        local index = (self.page - 1) * per_page + i
        local row = self.row_at and self.row_at(index) or self.rows[index]
        stack[#stack + 1] = self:_row(row, w, row_h)
        stack[#stack + 1] = line(w)
    end
    local residual = math.max(1, body_h - shown * (row_h + 1))
    if count == 0 and self.empty_text then
        stack[#stack + 1] = frame(label(self.empty_text, 18, w - scale(38), true), w, residual)
    else
        stack[#stack + 1] = blank(w, residual)
    end
    if self.pages > 1 then
        local fh, fw = scale(48), math.floor(w / 3)
        local footer = HorizontalGroup:new{
            align = "center",
            self:_target(function() self:advance(-1) end, frame(label("‹  上一屏", 15, fw, self.page == 1), fw, fh)),
            frame(label(string.format("%d / %d", self.page, self.pages), 14, fw, true), fw, fh),
            self:_target(function() self:advance(1) end, frame(label("下一屏  ›", 15, fw, self.page == self.pages), w - 2 * fw, fh)),
        }
        stack[#stack + 1] = line(w)
        stack[#stack + 1] = footer
    end
    self[1] = FrameContainer:new{ padding = 0, bordersize = 0, background = WHITE, width = w, height = h, stack }
    UIManager:setDirty(self, "ui", self.dimen)
end

function Page:init()
    self.dimen = Screen:getSize()
    self.rows = self.rows or {}
    self.ges_events = {
        TapPage = { GestureRange:new{ ges = "tap", range = self.dimen } },
        SwipePage = { GestureRange:new{ ges = "swipe", range = self.dimen } },
    }
    self.key_events.Close = { { "Back" } }
    self:update()
end

function Page:onSetDimensions(dimen)
    if dimen and (self.dimen.w ~= dimen.w or self.dimen.h ~= dimen.h) then
        self.dimen.w, self.dimen.h = dimen.w, dimen.h
        self:update()
    end
end

function Page:advance(delta)
    local page = math.max(1, math.min(self.pages, self.page + delta))
    if page ~= self.page then self:update(nil, page) end
end

function Page:onSwipePage(_, ges)
    if ges.direction == "north" or ges.direction == "west" then
        self:advance(1)
    elseif ges.direction == "south" or ges.direction == "east" then
        self:advance(-1)
    end
    return true
end

function Page:onTapPage(_, ges)
    for _, target in ipairs(self.targets) do
        if target.box.dimen and target.box.dimen:contains(ges.pos) then
            if target.with_position then target.callback(ges.pos) else target.callback() end
            break
        end
    end
    return true
end

function Page:onClose()
    UIManager:close(self)
    return true
end

function Page:onCloseWidget()
    self.closed = true
    if self.on_close then self.on_close(self) end
end

function Page.show(opts)
    local view = Page:new(opts)
    UIManager:show(view)
    return view
end

return Page
