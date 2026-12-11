#!/bin/sh
# 部署 PotatoReader 和启动入口。
# 用法：./deploy_unified.sh [Kindle 挂载点]（默认 /Volumes/Kindle）
#
# 先在设备上暂存并校验，再用改名切换，中途失败不会丢掉已安装的版本。
set -eu
export COPYFILE_DISABLE=1

SRC=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(dirname "$SRC")
DEV=${1:-/Volumes/Kindle}
PLUGINS="$DEV/koreader/plugins"
PATCHES="$DEV/koreader/patches"
PLUGIN_SRC="$SRC/unified_ui.koplugin"
PLUGIN_DST="$PLUGINS/unified_ui.koplugin"
STAGE="$PLUGINS/.unified_ui.koplugin.new"
OLD="$PLUGINS/.unified_ui.koplugin.old"
PATCH_SRC="$SRC/patches/2-unified-startup.lua"
FANQIE_SRC="$ROOT/01-fanqie-plugin/fanqie.koplugin"
FANQIE_DST="$PLUGINS/fanqie.koplugin"
# 西红柿上游插件被替换的四个文件，其余文件保持上游原样。
FANQIE_FILES="main.lua fanqie/bookshelf.lua fanqie/qrlogin.lua fanqie/download.lua"

die() { echo "$1" >&2; exit 1; }

cleanup() {
    rm -rf "$STAGE"
    if [ -d "$FANQIE_DST" ]; then
        for f in $FANQIE_FILES; do rm -f "$FANQIE_DST/$f.potato-new"; done
    fi
}
trap cleanup EXIT

# Kindle 的 FAT 分区会生成 AppleDouble 文件，不能留在插件目录。
clean_junk() {
    find "$1" -type f \( -name '._*' -o -name '.DS_Store' \) -exec rm -f {} +
}

# ---- 预检：任何一项不满足都不会改动设备 ----
# 提示里的中文标点紧跟变量时必须加花括号：C 区域设置下 bash 会把全角标点的首字节
# 当成变量名的一部分，在 set -u 下报 unbound variable。
[ -d "$PLUGINS" ] || die "找不到 ${PLUGINS}，请先挂载已越狱的 Kindle。"
[ -d "$PLUGIN_SRC" ] || die "找不到本地插件目录：$PLUGIN_SRC"
[ -f "$PATCH_SRC" ] || die "找不到启动补丁：$PATCH_SRC"
if [ -d "$FANQIE_DST" ]; then
    for f in $FANQIE_FILES; do
        [ -f "$FANQIE_SRC/$f" ] || die "本地西红柿兼容文件缺失：$f"
    done
fi

echo "部署 PotatoReader 到：$DEV"

# ---- 暂存并校验 ----
rm -rf "$STAGE" "$OLD"
cp -R "$PLUGIN_SRC" "$STAGE"
clean_junk "$STAGE"
diff -r -x '._*' -x .DS_Store "$PLUGIN_SRC" "$STAGE" >/dev/null \
    || die "插件复制校验失败，设备上的旧版本未改动。请检查存储空间。"

if [ -d "$FANQIE_DST" ]; then
    for f in $FANQIE_FILES; do
        cp "$FANQIE_SRC/$f" "$FANQIE_DST/$f.potato-new"
        cmp -s "$FANQIE_SRC/$f" "$FANQIE_DST/$f.potato-new" \
            || die "西红柿兼容文件校验失败：$f"
    done
fi

# ---- 切换 ----
if [ -d "$PLUGIN_DST" ]; then mv "$PLUGIN_DST" "$OLD"; fi
if ! mv "$STAGE" "$PLUGIN_DST"; then
    if [ -d "$OLD" ]; then mv "$OLD" "$PLUGIN_DST"; fi
    die "切换插件目录失败，已恢复旧版本。"
fi
rm -rf "$OLD"
rm -f "$PLUGINS"/._unified_ui.koplugin

if [ -d "$FANQIE_DST" ]; then
    for f in $FANQIE_FILES; do mv -f "$FANQIE_DST/$f.potato-new" "$FANQIE_DST/$f"; done
    echo "已更新西红柿兼容文件。"
else
    echo "未检测到西红柿内容插件，已跳过兼容文件。"
fi

mkdir -p "$PATCHES"
cp "$PATCH_SRC" "$PATCHES/"
sync

echo "部署完成。重启 KOReader 后进入「PotatoReader」。"
