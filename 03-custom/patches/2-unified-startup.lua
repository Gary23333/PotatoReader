-- 从 KOReader 的文件管理器进入书架。创建 unified_autostart.off 可临时关闭。
local logger = require("logger")
local lfs = require("libs/libkoreader-lfs")

if lfs.attributes("/mnt/us/unified_autostart.off", "mode") == "file" then return end

local disabled = G_reader_settings:readSetting("plugins_disabled", {})
if disabled.unified_ui then return end

-- 从旧版项目首页迁移。保留旧插件文件，便于通过插件管理恢复。
if G_reader_settings:readSetting("start_with") == "homescreen_simpleui" then
    disabled.simpleui = true
    disabled.fanqie_ui = true
    G_reader_settings:saveSetting("plugins_disabled", disabled)
    G_reader_settings:saveSetting("start_with", "filemanager")
    G_reader_settings:flush()
end

local UIManager = require("ui/uimanager")
local FileManager = require("apps/filemanager/filemanager")
local show_files = FileManager.showFiles

function FileManager:showFiles(...)
    show_files(self, ...)
    local manager = FileManager.instance
    local shelf = manager and manager.unified_ui
    if not shelf then return end

    UIManager:nextTick(function()
        if FileManager.instance ~= manager or UIManager:getTopmostVisibleWidget() ~= manager then return end
        local ok, view = pcall(shelf.open, shelf)
        if not ok then
            logger.warn("[unified-startup] cannot open shelf:", tostring(view))
        elseif view then
            logger.info("[unified-startup] unified shelf opened")
        end
    end)
end
