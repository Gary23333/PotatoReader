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
