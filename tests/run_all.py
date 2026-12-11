#!/usr/bin/env python3
"""Run all local Lua syntax checks and behavior suites."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import sys
import tempfile

try:
    from lupa import lua51
    LuaRuntime = lua51.LuaRuntime
except ImportError:
    print("Missing test dependency: python -m pip install -r tests/requirements-test.txt", file=sys.stderr)
    raise SystemExit(2)

ROOT = Path(__file__).resolve().parents[1]
TESTS = ROOT / "tests"
UNIFIED = ROOT / "03-custom" / "unified_ui.koplugin"
FANQIE = ROOT / "01-fanqie-plugin" / "fanqie.koplugin"


def runtime() -> LuaRuntime:
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.globals().ROOT = str(ROOT)
    lua.globals().UNIFIED_ROOT = str(UNIFIED)
    lua.globals().FANQIE_ROOT = str(FANQIE)
    lua.globals().TEST_ROOT = str(TESTS)
    package_path = ";".join([
        str(UNIFIED / "?.lua"),
        str(FANQIE / "?.lua"),
        str(TESTS / "?.lua"),
    ])
    lua.execute("package.path = ... .. ';' .. package.path", package_path)
    lua.execute('require("test_helpers")')
    return lua


def install_json(lua):
    # KOReader supplies "json" on-device. Use Python's parser for the host test.
    def to_lua(value):
        if isinstance(value, dict):
            return lua.table_from({key: to_lua(child) for key, child in value.items()})
        if isinstance(value, list):
            return lua.table_from([to_lua(child) for child in value])
        return value

    def to_python(value):
        if lua51.lua_type(value) != "table":
            return value
        keys = list(value.keys())
        if keys and all(isinstance(key, int) and 1 <= key <= len(keys) for key in keys):
            return [to_python(value[index]) for index in range(1, len(keys) + 1)]
        return {key: to_python(child) for key, child in value.items()}

    lua.execute("""
        local decode, encode = ...
        package.preload.json = function() return { decode = decode, encode = encode } end
    """, lambda payload: to_lua(json.loads(payload)),
        lambda table: json.dumps(to_python(table), ensure_ascii=False))


def main() -> int:
    luajit = os.environ.get("LUAJIT") or shutil.which("luajit")
    if not luajit:
        print("LuaJIT is required for syntax checks; set LUAJIT to its executable path.", file=sys.stderr)
        return 2
    production_roots = [FANQIE, ROOT / "03-custom"]
    lua_files = sorted(path for root in production_roots for path in root.rglob("*.lua"))
    for path in lua_files + sorted(TESTS.glob("*.lua")):
        env = os.environ.copy()
        env["LUA_FILE"] = str(path)
        result = subprocess.run(
            [luajit, "-e", "assert(loadfile(os.getenv('LUA_FILE')))"],
            env=env,
            capture_output=True,
            text=True,
        )
        if result.returncode:
            print(result.stdout + result.stderr, file=sys.stderr)
            raise RuntimeError(f"LuaJIT syntax check failed: {path}")
    for path in sorted((ROOT / "03-custom").glob("*.sh")):
        subprocess.run(["sh", "-n", str(path)], check=True)
    print(f"Syntax: {len(lua_files)} production Lua files and {len(list(TESTS.glob('*.lua')))} test Lua files passed")

    import deploy_check
    print(f"PASS deploy_unified.sh: {deploy_check.run()} checks")

    total = 0
    for spec in sorted(TESTS.glob("*_spec.lua")):
        lua = runtime()
        code = spec.read_text(encoding="utf-8")
        if spec.name in {"audiobooks_spec.lua", "weread_spec.lua", "mimo_tts_spec.lua", "fanqie_spec.lua"}:
            install_json(lua)
            with tempfile.TemporaryDirectory() as directory:
                lua.globals().TEMP_ROOT = directory
                lua.execute(code)
        else:
            lua.execute(code)
        count = int(lua.globals().ASSERTIONS)
        total += count
        print(f"PASS {spec.name}: {count} assertions")
    print(f"ALL PASS: {len(list(TESTS.glob('*_spec.lua')))} suites, {total} assertions")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
