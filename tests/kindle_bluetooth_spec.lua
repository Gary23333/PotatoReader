local replies = {}
local writes = {}
io.popen = function(command)
    local key = command:match("com%.lab126%.%w+ (%w+)")
    return {
        read = function() return replies[key] or "" end,
        close = function() end,
    }
end
os.execute = function(command)
    writes[#writes + 1] = command
    return 0
end

local Bluetooth = require("unified.kindle_bluetooth")
eq(Bluetooth.status().powered, nil)
replies.BTstate = "0\n"
eq(Bluetooth.status().powered, false)
replies.isAudibleAvailable = "0\n"
check(Bluetooth.setPower(true))
contains(writes[1], "BTenable 1:1")
check(not Bluetooth.setConnected("bad; address", true))
eq(#writes, 1)

replies.BTstate = "1\n"
replies.ListPaired = [[Hash Index: 0
  bd_name = "音箱"
  bd_address = "aa:bb:cc:dd:ee:01"
Hash Index: 1
  bd_address = "AA:BB:CC:DD:EE:02"
  bd_name = "耳机"
]]
replies.ListConnected = [[Hash Index: 0
  bd_address = "aa:bb:cc:dd:ee:02"
]]
replies.audioOutputConnected = "1"
local status = Bluetooth.status()
eq(status.powered, true)
eq(status.audio_connected, true)
eq(#status.devices, 2)
eq(status.devices[1].name, "耳机")
eq(status.devices[1].connected, true)
eq(status.devices[2].connected, false)
check(Bluetooth.setConnected(status.devices[1].address, false))
contains(writes[2], "Disconnect AA:BB:CC:DD:EE:02")

check(Bluetooth.scan())
contains(writes[#writes], "triggerBTscan 1")
check(not Bluetooth.pair("ABC; bad"))
check(not Bluetooth.setConnected(nil,true))
replies.ListDiscovered = [[Hash Index: 0
  bd_name = "新耳机"
  bd_address = "00:11:22:33:44:55"
Hash Index: 1
  bd_address = "AA:BB:CC:DD:EE:01"
]]
local scanned=Bluetooth.status(true)
eq(#scanned.devices,3)
eq(scanned.devices[1].paired,true)
eq(scanned.devices[2].name,"音箱")
eq(scanned.devices[3].paired,false)
check(Bluetooth.pair(scanned.devices[3].address))
contains(writes[#writes],"Bond 00:11:22:33:44:55")

local manager=install_common_stubs()
local queue={}
function manager:scheduleIn(_,fn) queue[#queue+1]=fn end
local function tick() table.remove(queue,1)() end
local controller={}
function controller:_page(field,opts)
    self[field]=opts
    function opts:update(rows) self.rows=rows end
    return opts
end
function controller:_closeDialog(field) self[field].closed=true;self[field]=nil end
local panel=require("unified.ui.bluetooth_panel")
replies.ListConnected=""
replies.audioOutputConnected="0"
local resumed=false
local page=panel.show(controller,function() resumed=true end)
eq(page.title,"蓝牙连接")
local function row(name)
    for _,r in ipairs(page.rows) do if r.label==name then return r end end
end
eq(row("蓝牙音频输出").hint,"未就绪")
eq(row("新耳机"),nil)
row("搜索附近设备").callback()
for _=1,6 do tick() end
eq(row("新耳机").hint,"配对")
row("新耳机").callback()
contains(writes[#writes],"Bond 00:11:22:33:44:55")
replies.ListPaired=replies.ListPaired..[[Hash Index: 2
  bd_name = "新耳机"
  bd_address = "00:11:22:33:44:55"
]]
tick()
contains(writes[#writes],"Connect 00:11:22:33:44:55")
replies.ListConnected=replies.ListDiscovered:match("^(.-)Hash Index: 1")
tick()
check(not row("返回继续"))
replies.audioOutputConnected="1"
tick()
eq(row("新耳机").hint,"断开")
eq(row("蓝牙音频输出").hint,"已就绪")
row("返回继续").callback()
check(resumed)
eq(controller._bluetooth,nil)
page=panel.show(controller)
row("新耳机").callback()
controller:_closeDialog("_bluetooth")
tick()
eq(#queue,0)
page=panel.show(controller)
row("新耳机").callback()
for _=1,10 do tick() end
contains(page.subtitle,"未确认成功")
check(not row("新耳机").disabled)
