"""Apply to a staging copy after the title's Android overlay and before Godot export."""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
GAMES = {"sevendistrictreckoning"}

def install(project, package):
    game = package.removeprefix("tw.mars.")
    if game not in GAMES or package != "tw.mars." + game:
        raise ValueError("Unknown Google Play package")
    project = Path(project)
    edits = {}

    def patch(name, anchor, value, before=False, replace=False):
        path = project / name
        old = edits.get(path) or path.read_bytes().decode("utf-8").replace("\r\r\n","\n").replace("\r\n","\n")
        new = value if replace else (value + anchor if before else anchor + value)
        if old.count(new) == 1:
            return
        if old.count(anchor) != 1:
            raise ValueError(f"{path}: expected one {anchor!r}, got {old.count(anchor)}")
        edits[path] = old.replace(anchor, new)

    config = project / "project.godot"
    if "[autoload]" not in config.read_text("utf-8"):
        edits[config] = config.read_text("utf-8").rstrip()+"\n\n[autoload]\n"
    patch("project.godot", "[autoload]\n", 'MarsGames="*res://mars_games.gd"\n')
    plugin = "android/build/src/main/"
    manifest = project / plugin / "AndroidManifest.xml"
    xml = manifest.read_text("utf-8")
    registration = '<meta-data android:name="org.godotengine.plugin.v2.MarsPlayPlugin" android:value="tw.mars.pgs.MarsPlayPlugin" />'
    if xml.count("org.godotengine.plugin.v2.MarsPlayPlugin") != xml.count(registration):
        raise ValueError("Unexpected existing MarsPlayPlugin registration")
    if registration in xml:
        first, rest = xml.split(registration, 1)
        edits[manifest] = first + registration + rest.replace(registration, "")
    else:
        patch(plugin+"AndroidManifest.xml", "</application>", registration + "\n    ", True)

    patch("scripts/ui/game_hud.gd", '\t_open("settings","畫面與操作","可調整畫質、視角、音效與戰鬥難度；設定會隨進度儲存。")\n',
          '\tif MarsGames.available(): _button("Play Games", MarsGames.open)\n')
    patch("scripts/main.gd", '\tvar error: int = SaveScript.save_state(_snapshot(), 98 if is_test_mode else 1)\n',
          '\tif error == OK and not is_test_mode: MarsGames.district_score(missions.to_dict())\n')
    patch("scripts/main.gd", '\tstartup_complete = true\n',
          '\tif MarsGames.available() and not is_test_mode:\n\t\tvar previous: Variant = SaveScript.load_state(1).get("missions")\n\t\tif previous is Dictionary: MarsGames.district_score(previous)\n')
    target = project / plugin / "java/tw/mars/pgs/MarsPlayPlugin.java"
    target.parent.mkdir(exist_ok=True, parents=True)
    edits[target] = (HERE / target.name).read_text("utf-8")
    edits[project / "mars_games.gd"] = (HERE / "common.gd").read_text("utf-8").replace("@GAME@",game) + "\n" + (HERE / (game+".gd")).read_text("utf-8")
    for path, source in edits.items():
        path.write_text(source, encoding="utf-8", newline="\n")
    return game


if __name__ == "__main__":
    import argparse
    import apply
    parser = argparse.ArgumentParser()
    parser.add_argument("project", type=Path)
    parser.add_argument("--live", action="store_true")
    args = parser.parse_args()
    package = "tw.mars.sevendistrictreckoning"
    module = args.project / "android/build"
    if args.live and not apply.GAMES[package]["approvedConfig"]:
        raise SystemExit("Set your own verified Play Games IDs first")
    install(args.project, package)
    apply.install(module, package, test=not args.live)
