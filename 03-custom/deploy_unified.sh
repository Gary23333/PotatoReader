#!/bin/sh
# 部署PotatoReader 和启动入口。
# 用法：./deploy_unified.sh [Kindle 挂载点]（默认 /Volumes/Kindle）
set -eu
export COPYFILE_DISABLE=1

SRC=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(dirname "$SRC")
DEV=${1:-/Volumes/Kindle}
PLUGINS="$DEV/koreader/plugins"
FANQIE_SRC="$ROOT/01-fanqie-plugin/fanqie.koplugin"
FANQIE_DST="$PLUGINS/fanqie.koplugin"

[ -d "$PLUGINS" ] || { echo "找不到 $PLUGINS，请先挂载已越狱的 Kindle。" >&2; exit 1; }
echo "部署统一书架到：$DEV"
if [ -d "$FANQIE_DST" ]; then
    [ -d "$FANQIE_SRC" ] || { echo "本地西红柿兼容文件缺失。" >&2; exit 1; }
    cp "$FANQIE_SRC/main.lua" "$FANQIE_DST/main.lua"
    cp "$FANQIE_SRC/fanqie/bookshelf.lua" "$FANQIE_DST/fanqie/bookshelf.lua"
    cp "$FANQIE_SRC/fanqie/qrlogin.lua" "$FANQIE_DST/fanqie/qrlogin.lua"
    cp "$FANQIE_SRC/fanqie/download.lua" "$FANQIE_DST/fanqie/download.lua"
fi
rm -rf "$PLUGINS/unified_ui.koplugin"
cp -R "$SRC/unified_ui.koplugin" "$PLUGINS/unified_ui.koplugin"
# Kindle 的 FAT 分区会生成 AppleDouble 文件，不能留在插件目录。
rm -f "$PLUGINS"/._unified_ui.koplugin \
    "$PLUGINS/unified_ui.koplugin"/._* \
    "$PLUGINS/unified_ui.koplugin/unified"/._* \
    "$PLUGINS/unified_ui.koplugin/unified/sources"/._* \
    "$PLUGINS/unified_ui.koplugin/unified/ui"/._*

mkdir -p "$DEV/koreader/patches"
cp "$SRC/patches/2-unified-startup.lua" "$DEV/koreader/patches/"
sync

echo "部署完成。重启 KOReader 后进入「PotatoReader」。"
