local ui = install_common_stubs()
local timers, jobs, visible = {}, {}, {}
local now = 1780000000
os.time = function() return now end
function ui:scheduleIn(delay, cb) timers[cb] = now + delay end
function ui:unschedule(cb) timers[cb] = nil end
function ui:show(widget)
    visible[widget] = true
    last_shown = widget
end
function ui:close(widget)
    visible[widget] = nil
    if widget.dismiss_callback then widget.dismiss_callback() end
end
local function advance(seconds)
    now = now + seconds
    while true do
        local next_task
        for cb, deadline in pairs(timers) do
            if deadline <= now then next_task = cb; break end
        end
        if not next_task then return end
        timers[next_task] = nil
        next_task()
    end
end

local device = { screen = { getWidth = function() return 600 end, getHeight = function() return 800 end } }
package.preload["device"] = function() return device end
package.preload["ui/widget/qrmessage"] = function() return widget_class() end
package.preload["ui/widget/infomessage"] = function() return widget_class() end
package.preload["fanqie.cookie"] = function() return {} end
package.preload["fanqie.helper"] = function() return {} end
package.preload["fanqie.logger"] = function()
    local function ignore() end
    return { debug = ignore, warn = ignore, info = ignore }
end
package.preload["fanqie.async"] = function()
    return { run = function(_, done, options)
        local job = { done = done }
        jobs[#jobs + 1] = job
        function job.cancel()
            job.cancelled = true
            if options.on_cancel then options.on_cancel() end
        end
        return job
    end }
end

local plugin = {}
function plugin:showBusy() self._busy_msg = {} end
function plugin:closeBusy() self._busy_msg = nil end
local settings = { writes = 0 }
function settings:set(key, value) self[key] = value end
function settings:flush() self.writes = self.writes + 1 end
local QR = require("fanqie.qrlogin")
local function start()
    local login = QR:new({}, settings, plugin)
    login:start()
    return login
end
local function issue(duration)
    local login = start()
    jobs[#jobs].done(true, { token = "test", qr_url = "test", expire_time = duration })
    return login
end
local function stopped(login)
    eq(login.dialog, nil)
    eq(plugin._qr_login, nil)
    eq(plugin._busy_msg, nil)
    eq(next(timers), nil)
end

-- 网络失败后需要保留重试路径，过期计时独立于网络。
local login = issue(30)
local first = login.dialog
check(visible[first])
local failed = jobs[#jobs]
failed.done(false, nil, "async timeout")
advance(2)
check(jobs[#jobs] ~= failed)
local pending = jobs[#jobs]
advance(28)
stopped(login)
check(pending.cancelled)
check(not visible[first])
eq(last_shown.toast, true)
eq(last_shown.modal, false)
eq(last_shown.timeout, 3)
contains(last_shown.text, "已过期")
pending.done(true, { has_sessionid = true, jar = { sessionid = "stale" } })
eq(settings.writes, 0)

-- 服务端过期、毫秒时间戳、已过期时间和本地最长等待。
login = issue(now + 40)
jobs[#jobs].done(true, { status = "expired" })
stopped(login)
login = issue((now + 10) * 1000)
advance(10)
stopped(login)
login = issue(now - 1)
stopped(login)
login = issue(0)
advance(300)
stopped(login)

-- 重复进入后旧请求和旧弹窗均不能影响新会话。
local old = start()
local stale = jobs[#jobs]
login = start()
local busy = plugin._busy_msg
check(stale.cancelled)
stale.done(false, nil, "late")
eq(plugin._busy_msg, busy)
jobs[#jobs].done(false, nil, "timeout")
stopped(login)
login = issue(60)
local qr = login.dialog
ui:close(qr)
stopped(login)
check(jobs[#jobs].cancelled)
login = issue(60)
jobs[#jobs].done(true, { status = "confirmed", redirect_url = "https://example.invalid/" })
check(plugin._busy_msg)
jobs[#jobs].done(false, nil, "timeout")
stopped(login)
login = issue(60)
jobs[#jobs].done(true, { has_sessionid = true, jar = { sessionid = "mock" } })
eq(settings.cookies.sessionid, "mock")
eq(settings.writes, 1)
eq(login.login_completed, true)
stopped(login)
login = issue(60)
jobs[#jobs].done(true, { status = "confirmed", jar = {} })
eq(settings.writes, 1)
stopped(login)
device.screen_saver_mode = true
login = issue(60)
local before = last_shown
jobs[#jobs].done(true, { status = "expired" })
stopped(login)
eq(last_shown, before)

-- 用真实书源适配器和扫码模块联测。异步网络仍由测试驱动。
plugin.name, plugin.client, plugin.settings = "fanqie", {}, settings
function settings:is_cookie_configured() return self.cookies and self.cookies.sessionid ~= nil end
local source = require("unified.sources.fanqie").new(function() return plugin end)
device.screen_saver_mode = false
local changed = 0
check(source:login(function() changed = changed + 1 end))
login = plugin._qr_login
jobs[#jobs].done(true, { token = "one", qr_url = "test", expire_time = 300 })
local old_dialog = login.dialog
local old_job = jobs[#jobs]
advance(120)
check(old_job.cancelled and not visible[old_dialog])
eq(plugin._qr_login, login)
old_job.done(true, { has_sessionid = true, jar = { sessionid = "stale" } })
eq(changed, 0)
jobs[#jobs].done(true, { token = "two", qr_url = "test", expire_time = 30 })
check(login.dialog and login.dialog ~= old_dialog)
advance(30)
stopped(login)
eq(last_shown.modal, false)
eq(last_shown.toast, true)
eq(next(timers), nil)
check(source:login(function() changed = changed + 1 end))
jobs[#jobs].done(true, { token = "third", qr_url = "test", expire_time = 30 })
jobs[#jobs].done(true, { has_sessionid = true, jar = { sessionid = "fixture" } })
eq(changed, 1)
eq(settings.writes, 2)
eq(next(timers), nil)
check(source:login())
login = plugin._qr_login
jobs[#jobs].done(true, { token = "fourth", qr_url = "test", expire_time = 30 })
device.screen_saver_mode = true
before = last_shown
advance(30)
stopped(login)
eq(last_shown, before)
eq(next(timers), nil)
