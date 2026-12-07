local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Widget = require("ui/widget/widget")

local Slider = Widget:extend{ step = 1, knob_size = 8 }

function Slider:_radius()
    return math.max(4, math.floor(Device.screen:scaleBySize(self.knob_size) + 0.5))
end

function Slider:paintTo(bb, x, y)
    local bounds = self.dimen
    bounds.x, bounds.y = x, y
    local radius = self:_radius()
    local length = bounds.w - 2 * radius
    local fraction = (self.value - self.minimum) / (self.maximum - self.minimum)
    local filled = math.floor(math.max(0, math.min(1, fraction)) * length + 0.5)
    local knob = x + radius + filled
    local middle = y + math.floor(bounds.h / 2)
    local band = math.max(1, math.floor(Device.screen:scaleBySize(2) + 0.5))
    bb:paintRoundedRect(x + radius, middle - band, length, 2 * band, Blitbuffer.COLOR_GRAY_B, band)
    if filled > 0 then
        bb:paintRect(x + radius, middle - band, filled, 2 * band, Blitbuffer.COLOR_BLACK)
    end
    bb:paintRoundedRect(knob - radius, middle - radius, 2 * radius, 2 * radius, Blitbuffer.COLOR_BLACK, radius)
    bb:paintRoundedRect(knob - radius + 2, middle - radius + 2, 2 * radius - 4, 2 * radius - 4, Blitbuffer.COLOR_WHITE, radius - 2)
end

function Slider:normalize(value)
    if value <= self.minimum then return self.minimum end
    if value >= self.maximum then return self.maximum end
    if self.anchor and math.abs(value - self.anchor) < self.step / 2 then return self.anchor end
    return math.min(self.maximum, self.minimum + self.step * math.floor((value - self.minimum) / self.step + 0.5))
end

function Slider:valueAt(x)
    local bounds = self.dimen
    local radius = self:_radius()
    local fraction = math.max(0, math.min(1, (x - bounds.x - radius) / (bounds.w - 2 * radius)))
    return self:normalize(self.minimum + fraction * (self.maximum - self.minimum))
end

return Slider
