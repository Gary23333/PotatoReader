-- KOReader 加载设置后，首次安装时选定项目的息屏图。
local logger = require("logger")
local lfs = require("libs/libkoreader-lfs")

local marker = "/mnt/us/.fanqie_screensaver_applied"
local image_path = "/mnt/us/screensaver/sleep-cat.png"

local previous = io.open(marker, "r")
if previous then
    local version = previous:read("*l")
    previous:close()
    if version == "sleep-cat-v1" then return end
end

if lfs.attributes(image_path, "mode") ~= "file" then
    logger.warn("[fanqie-screensaver] image missing:", image_path)
    return
end

G_reader_settings:saveSetting("screensaver_document_cover", image_path)
G_reader_settings:saveSetting("screensaver_type", "document_cover")
G_reader_settings:saveSetting("screensaver_img_background", "white")
G_reader_settings:saveSetting("screensaver_show_message", false)
G_reader_settings:flush()

local file, err = io.open(marker, "w")
if not file then
    logger.warn("[fanqie-screensaver] could not write marker:", err)
    return
end
file:write("sleep-cat-v1\n")
file:close()
logger.info("[fanqie-screensaver] applied:", image_path)
