"""Exercise 03-custom/deploy_unified.sh against a fake Kindle mount."""
from pathlib import Path
import filecmp
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
FANQIE_FILES = ["main.lua", "fanqie/bookshelf.lua", "fanqie/qrlogin.lua", "fanqie/download.lua"]
JUNK = ("._", ".DS_Store")


def is_junk(name: str) -> bool:
    return name.startswith("._") or name == ".DS_Store"


def same_tree(left: Path, right: Path) -> bool:
    """True when both trees hold identical files, ignoring AppleDouble junk."""
    def walk(cmp: filecmp.dircmp) -> bool:
        if [n for n in cmp.left_only if not is_junk(n)] or [n for n in cmp.right_only if not is_junk(n)]:
            return False
        if cmp.funny_files or cmp.diff_files:
            return False
        return all(walk(sub) for sub in cmp.subdirs.values())
    return walk(filecmp.dircmp(left, right, ignore=[]))


def find_junk(root: Path):
    return [p for p in root.rglob("*") if is_junk(p.name)]


def deploy(script: Path, device: Path):
    return subprocess.run(["sh", str(script), str(device)], capture_output=True,
                          text=True, encoding="utf-8", errors="replace")


def make_project(base: Path) -> Path:
    """A copy of the deploy inputs so a test can plant junk without touching the repo."""
    project = base / "project"
    shutil.copytree(ROOT / "03-custom", project / "03-custom",
                    ignore=shutil.ignore_patterns("fanqie_ui.koplugin", "screensaver"))
    for name in FANQIE_FILES:
        target = project / "01-fanqie-plugin" / "fanqie.koplugin" / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT / "01-fanqie-plugin" / "fanqie.koplugin" / name, target)
    return project


def run() -> int:
    checks = 0
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        project = make_project(base)
        script = project / "03-custom" / "deploy_unified.sh"
        plugin_src = project / "03-custom" / "unified_ui.koplugin"

        # AppleDouble files in the source must not reach the device, at any depth.
        (plugin_src / "._main.lua").write_text("junk")
        (plugin_src / "unified" / "ui" / "icons" / "._library.svg").write_text("junk")
        (plugin_src / "unified" / ".DS_Store").write_text("junk")

        # 1. Not mounted: refuse and create nothing.
        missing = base / "missing"
        result = deploy(script, missing)
        assert result.returncode != 0 and "找不到" in result.stderr, result
        assert not missing.exists()
        checks += 2

        # 2. Kindle without the Fanqie plugin: PotatoReader installs, nothing else appears.
        device = base / "kindle"
        (device / "koreader" / "plugins").mkdir(parents=True)
        result = deploy(script, device)
        assert result.returncode == 0, result.stderr
        plugins = device / "koreader" / "plugins"
        assert same_tree(plugin_src, plugins / "unified_ui.koplugin")
        assert not find_junk(plugins / "unified_ui.koplugin")
        assert not (plugins / "fanqie.koplugin").exists()
        assert (device / "koreader" / "patches" / "2-unified-startup.lua").is_file()
        assert sorted(p.name for p in plugins.iterdir()) == ["unified_ui.koplugin"], list(plugins.iterdir())
        checks += 5

        # 3. Fanqie installed: only its four files change, upstream files stay put.
        fanqie = plugins / "fanqie.koplugin"
        (fanqie / "fanqie").mkdir(parents=True)
        (fanqie / "main.lua").write_text("upstream")
        for name in FANQIE_FILES[1:]:
            (fanqie / name).write_text("upstream")
        (fanqie / "fanqie" / "client.lua").write_text("upstream-client")
        (plugins / "unified_ui.koplugin" / "stale.lua").write_text("from an older release")
        result = deploy(script, device)
        assert result.returncode == 0, result.stderr
        for name in FANQIE_FILES:
            source = project / "01-fanqie-plugin" / "fanqie.koplugin" / name
            assert (fanqie / name).read_bytes() == source.read_bytes(), name
        assert (fanqie / "fanqie" / "client.lua").read_text() == "upstream-client"
        assert not (plugins / "unified_ui.koplugin" / "stale.lua").exists()
        assert same_tree(plugin_src, plugins / "unified_ui.koplugin")
        assert not list(fanqie.rglob("*.potato-new"))
        assert sorted(p.name for p in plugins.iterdir()) == ["fanqie.koplugin", "unified_ui.koplugin"]
        checks += 6

        # 4. Reinstalling is idempotent.
        result = deploy(script, device)
        assert result.returncode == 0, result.stderr
        assert same_tree(plugin_src, plugins / "unified_ui.koplugin")
        assert sorted(p.name for p in plugins.iterdir()) == ["fanqie.koplugin", "unified_ui.koplugin"]
        checks += 2

        # 5. A broken local input aborts before the installed copy is touched.
        installed = base / "snapshot"
        shutil.copytree(plugins / "unified_ui.koplugin", installed)
        (project / "03-custom" / "patches" / "2-unified-startup.lua").unlink()
        result = deploy(script, device)
        assert result.returncode != 0 and "启动补丁" in result.stderr, result
        assert same_tree(installed, plugins / "unified_ui.koplugin")
        checks += 2
        (project / "03-custom" / "patches" / "2-unified-startup.lua").write_text("-- restored")

        (project / "01-fanqie-plugin" / "fanqie.koplugin" / "fanqie" / "download.lua").unlink()
        result = deploy(script, device)
        assert result.returncode != 0 and "download.lua" in result.stderr, result
        assert same_tree(installed, plugins / "unified_ui.koplugin")
        assert (fanqie / "main.lua").read_bytes() == (project / "01-fanqie-plugin" / "fanqie.koplugin" / "main.lua").read_bytes()
        checks += 3
    return checks
