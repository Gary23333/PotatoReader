local UIManager = install_common_stubs()
local patches = ROOT .. "/03-custom/patches/"

local values = { start_with = "homescreen_simpleui", plugins_disabled = { other = true } }
local flush_count = 0
G_reader_settings = {
    readSetting = function(_, key, default) return values[key] or default end,
    saveSetting = function(_, key, value) values[key] = value end,
    flush = function() flush_count = flush_count + 1 end,
}

local files = {}
package.preload["libs/libkoreader-lfs"] = function()
    return { attributes = function(path) return files[path] and "file" end }
end

local image = "/mnt/us/screensaver/sleep-cat.png"
local marker = "/mnt/us/.fanqie_screensaver_applied"
local marker_contents = "applied"
local real_open = io.open
io.open = function(path, mode)
    if path ~= marker then return real_open(path, mode) end
    return {
        read = function() return marker_contents end,
        write = function(_, contents) marker_contents = contents:match("^[^\n]+") end,
        close = function() end,
    }
end

dofile(patches .. "2-fanqie-screensaver.lua")
eq(flush_count, 0)
eq(marker_contents, "applied")
files[image] = true
dofile(patches .. "2-fanqie-screensaver.lua")
eq(values.screensaver_type, "document_cover")
eq(values.screensaver_document_cover, image)
eq(values.screensaver_show_message, false)
eq(marker_contents, "sleep-cat-v1")
values.screensaver_type = "cover"
dofile(patches .. "2-fanqie-screensaver.lua")
eq(values.screensaver_type, "cover")
eq(flush_count, 1)
io.open = real_open

local open_count = 0
local shelf = { open = function() open_count = open_count + 1; return {} end }
local FileManager = {}
local function show_files(self, path)
    self.instance = { unified_ui = shelf, path = path }
    test_ui = self.instance
end
FileManager.showFiles = show_files
package.preload["apps/filemanager/filemanager"] = function() return FileManager end
function UIManager:nextTick(callback) self.pending = callback end

files["/mnt/us/unified_autostart.off"] = true
dofile(patches .. "2-unified-startup.lua")
eq(FileManager.showFiles, show_files)
eq(values.start_with, "homescreen_simpleui")
files["/mnt/us/unified_autostart.off"] = nil

dofile(patches .. "2-unified-startup.lua")
eq(values.start_with, "filemanager")
check(values.plugins_disabled.simpleui)
check(values.plugins_disabled.fanqie_ui)
check(values.plugins_disabled.other)
eq(flush_count, 2)

FileManager:showFiles("/mnt/us")
eq(FileManager.instance.path, "/mnt/us")
eq(open_count, 0)
UIManager.pending()
eq(open_count, 1)
FileManager:showFiles("/mnt/us/documents")
UIManager.pending()
eq(open_count, 2)
FileManager:showFiles("/mnt/us/documents")
test_ui = {}
UIManager.pending()
eq(open_count, 2)
