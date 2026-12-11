ASSERTIONS = 0

function check(value, message)
    ASSERTIONS = ASSERTIONS + 1
    if not value then error(message or "check failed", 2) end
end

function eq(actual, expected, message)
    ASSERTIONS = ASSERTIONS + 1
    if actual ~= expected then
        error((message or "not equal") .. ": expected " .. tostring(expected)
            .. ", got " .. tostring(actual), 2)
    end
end

function contains(text, fragment)
    ASSERTIONS = ASSERTIONS + 1
    if not tostring(text):find(fragment, 1, true) then
        error("expected " .. tostring(text) .. " to contain " .. fragment, 2)
    end
end

function extend(base, fields)
    local class = setmetatable(fields or {}, { __index = base })
    class.__index = class
    class.super = base
    function class:extend(fields)
        return extend(self, fields)
    end
    function class:new(opts)
        local object = opts or {}
        setmetatable(object, self)
        if object.init then object:init() end
        return object
    end
    return class
end

function widget_class(base)
    base = base or {}
    base = extend(base)
    function base:getSize()
        if self.dimen then return self.dimen end
        local child = self[1]
        return child and child.getSize and child:getSize() or { w = 0, h = 0 }
    end
    function base:clear()
        for i = 1, #self do self[i] = nil end
    end
    function base:resetLayout() end
    return base
end

function install_common_stubs()
    local UIManager = { shown = {}, closed = {}, scheduled = {} }
    function UIManager:show(widget) self.shown[#self.shown + 1] = widget; _G.last_shown = widget end
    function UIManager:close(widget) self.closed[#self.closed + 1] = widget; _G.last_closed = widget end
    function UIManager:scheduleIn(_, callback) callback() end
    function UIManager:unschedule() end
    function UIManager:nextTick(callback) callback() end
    function UIManager:setDirty() end
    function UIManager:getTopmostVisibleWidget() return _G.test_ui end
    package.preload["ui/uimanager"] = function() return UIManager end
    package.preload["gettext"] = function() return function(text) return text end end
    package.preload["ffi/util"] = function() return { template = function(fmt, ...)
        local args = {...}
        return (fmt:gsub("%%(%d+)", function(n) return tostring(args[tonumber(n)]) end))
    end } end
    package.preload["logger"] = function() return { warn = function() end, info = function() end } end
    return UIManager
end
