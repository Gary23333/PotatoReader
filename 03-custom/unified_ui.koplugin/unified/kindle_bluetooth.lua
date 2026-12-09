local Bluetooth = {}
local service = "com.lab126.btfd"
local audioservice = "com.lab126.audiomgrd"
local octet = "%x%x"
local address_pattern = "^" .. table.concat({ octet, octet, octet, octet, octet, octet }, ":") .. "$"

local function read(command)
    local pipe = io.popen(command .. " 2>/dev/null", "r")
    if not pipe then return "" end
    local output = pipe:read("*a") or ""
    pipe:close()
    return output:match("^%s*(.-)%s*$")
end

local function get(property, owner)
    return read("lipc-get-prop " .. (owner or service) .. " " .. property)
end

local function set(property, value)
    local status = os.execute("lipc-set-prop " .. service .. " " .. property .. " " .. value .. " 2>/dev/null")
    return status == 0 or status == true
end

function Bluetooth.power()
    local value = get("BTstate"):lower()
    if value == "true" then return true end
    if value == "false" then return false end
    local number = tonumber(value)
    if number then return number ~= 0 end
end

function Bluetooth.setPower(enabled)
    local value = enabled and "1" or "0"
    if get("isAudibleAvailable") == "0" then
        return set("BTenable", value .. ":1")
    end
    return set("BTenable", tostring(enabled)) or set("BTenable", value .. ":1")
end

local function readDevices(property, devices)
    local output = read("lipc-hash-prop " .. service .. " " .. property)
    -- Prefix a newline so the first record follows the same layout as the rest.
    output = "\n" .. output .. "\nHash Index:"
    local start = output:find("\nHash Index:", 1, true)
    while start do
        local next_record = output:find("\nHash Index:", start + 1, true)
        if not next_record then break end
        local entry = output:sub(start, next_record - 1)
        local address = entry:match('\n%s*bd_address%s*=%s*"([^"]+)"')
        local name = entry:match('\n%s*bd_name%s*=%s*"([^\n]*)"')
        if address and address:match(address_pattern) then
            address = address:upper()
            local device = devices[address] or { address = address }
            device.name = name and name ~= "" and name or device.name or address
            device.paired = device.paired or property == "ListPaired" or entry:find("is_paired%s*=%s*%(1%)") ~= nil
            device.connected = device.connected or property == "ListConnected" or entry:find("is_connected%s*=%s*%(1%)") ~= nil
            devices[address] = device
        end
        start = next_record
    end
end

function Bluetooth.audioReady()
    local route = get("audioOutputConnected", audioservice)
    if route == "0" or route == "1" then return route == "1" end
end

function Bluetooth.status(discover)
    local powered = Bluetooth.power()
    local result = { powered = powered, devices = {} }
    if not powered then return result end

    local devices = {}
    readDevices("ListPaired", devices)
    readDevices("ListConnected", devices)
    if discover then readDevices("ListDiscovered", devices) end
    result.audio_connected = Bluetooth.audioReady()
    for _, device in pairs(devices) do
        result.devices[#result.devices + 1] = device
    end
    table.sort(result.devices, function(first, second)
        if first.connected ~= second.connected then return first.connected end
        if first.paired ~= second.paired then return first.paired end
        if first.name ~= second.name then return first.name < second.name end
        return first.address < second.address
    end)
    return result
end

function Bluetooth.setConnected(address, connected)
    if type(address) ~= "string" or not address:match(address_pattern) then return false end
    return set(connected and "Connect" or "Disconnect", address)
end

function Bluetooth.scan()
    return set("triggerBTscan", "1")
end

function Bluetooth.pair(address)
    if type(address) ~= "string" or not address:match(address_pattern) then return false end
    return set("Bond", address)
end

return Bluetooth
