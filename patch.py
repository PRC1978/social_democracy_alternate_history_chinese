import argparse
from pathlib import Path
import hashlib
import json
import os
import re
import shutil
import struct
import tempfile
import winreg

WORK = Path(__file__).resolve().parent
GAME_FOLDER = "Social Democracy An Alternate History"
EXPECTED_VERSION = "1.5.0"
ORIGINAL_HASH = "e90c4338be1e6e0d084d3cff5438519c18745633b4e65340f6df7fa8b97400e3"
PATCH_HASH = "c259990677ad9c811e327737be068498c43d3ac2754102b67beeef1424c62361"
LABELS = {
    "game-title": "社会民主主义：架空历史",
    "main_tab": "概况", "politics_tab": "政治", "paramilitary_tab": "防卫",
    "poll_tab": "民调", "stats-link": "资料库", "save-link": "存档／读档",
    "options-link": "设置", "restart-link": "重新开始", "exit-link": "退出",
    "currently_playing_text": "正在播放：", "music_header_text": "音乐",
    "next_song_text": "下一首", "settings_text": "设置", "backgrounds_text": "背景：",
    "event_images_text": "事件图片：", "animations_text": "动画：", "music_text": "音乐：",
    "color_scheme_text": "配色：", "light_mode_label": "浅色", "dark_mode_label": "深色",
    "font_size_text": "字号：", "decrease_font_button": "− 缩小", "increase_font_button": "+ 放大",
    "import_save_label": "导入存档：", "language_text": "语言（切换会重新开始）：",
    "volume_label": "音量：", "pause-button-text": "暂停",
}
CLASSES = {
    "delete_button": "删除", "export_button": "导出", "load_button": "读取",
    "label_on": "开启", "label_off": "关闭", "close_button": "关闭",
}
EXTRA_ENGLISH = {
    "game-title": "Social Democracy: An Alternate History",
    "language_text": "Language (will restart game):", "volume_label": "Volume:",
    "pause-button-text": "Pause",
}
EXTRA_GERMAN = {
    "game-title": "Social Democracy: An Alternate History",
    "language_text": "Sprache (startet das Spiel neu):", "volume_label": "Lautstärke:",
    "pause-button-text": "Pause",
}

def js(data):
    return json.dumps(data, ensure_ascii=False)

def replace(source, before, after):
    assert source.count(before) == 1, before[:140]
    return source.replace(before, after, 1)

def patch_ui(bundle, game, index, preload, css):
    game_source = game.decode("utf8")
    # The installed bundle embeds an exact copy of the game-specific renderer.
    assert bundle.count(game) == 1
    new_game = replace(game_source, '  var ui;', '''  var ui;
  const languageKey = "SocialDemocracyAnAlternateHistory_language";
  const initialLanguage = localStorage[languageKey] || "zh";
  const languageFiles = {zh: "game-zh.json", de: "game-de.json"};
  window.localizedInitialGame = function(original) {
    if (!Object.hasOwn(languageFiles, initialLanguage)) return original;
    const url = new URL(languageFiles[initialLanguage], window.location.href);
    return window.require("node:fs").readFileSync(
      window.require("node:url").fileURLToPath(url), "utf8");
  };
  const labelsZh = ''' + js(LABELS) + ''';
  const classesZh = ''' + js(CLASSES) + ''';
  function setLanguage(language, reload) {
    ui.language = language;
    document.documentElement.lang = language === "zh" ? "zh-CN" : language;
    document.title = (language === "zh" ? "社会民主主义：架空历史" : "Social Democracy: An Alternate History") + " - Autumn Chen";
    window.updateSaveButtons();
    if (reload) {
      localStorage[languageKey] = language;
      ui.loadGame(languageFiles[language] || "game.json");
    }
  }
  window.loadChinese = function(reload = true) {
    setLanguage("zh", reload);
    for (const [id, text] of Object.entries(labelsZh)) {
      document.getElementById(id).textContent = text;
    }
    for (const [name, text] of Object.entries(classesZh)) {
      for (const element of document.getElementsByClassName(name)) {
        element.textContent = text;
      }
    }
    window.updateSaveButtons();
  };''')
    for name, lang, extras, filename in [
        ("English", "en", EXTRA_ENGLISH, "game.json"),
        ("German", "de", EXTRA_GERMAN, "game-de.json"),
    ]:
        start = f'''window.load{name} = function() {{
      ui.loadGame('{filename}');
      dendryUI.language = "{lang}";
      localStorage[dendryUI.save_prefix + '_language'] = "{lang}";
      var text_label_map_ids = {{'''
        new_game = replace(new_game, start, f'''window.load{name} = function(reload = true) {{
      setLanguage("{lang}", reload);
      var text_label_map_ids = {{''' + "\n" +
                           "".join(f"          {js(k)}: {js(v)},\n" for k, v in extras.items()))
    new_game = replace(new_game, '    // Add your custom code here.', '''    ui.save_prefix = "SocialDemocracyAnAlternateHistory";
    if (initialLanguage === "de") {
      window.loadGerman(false);
    } else if (initialLanguage === "en") {
      window.loadEnglish(false);
    } else {
      window.loadChinese(false);
    }''')
    new_game, count = re.subn(
        r"    if \(localStorage\[window\.dendryUI\.save_prefix \+ '_language'\]\) \{.*?\n    \}\n",
        "", new_game, count=1, flags=re.S)
    assert count == 1
    start = new_game.index('      if (window.dendryUI.language && window.dendryUI.language == "de") {',
                           new_game.index('window.updateSaveButtons = function'))
    end = new_game.index('\n  };', start)
    new_game = new_game[:start] + '''      const labels = {
          zh: {save: "保存", load: "读取"}, de: {save: "Speichern", load: "Laden"},
          en: {save: "Save", load: "Load"}
      };
      const localized = labels[window.dendryUI.language] || labels.en;
      for (const element of document.getElementsByClassName("save_button")) {
          const kind = Object.values(labels).some(value => value.load === element.textContent) ? "load" : "save";
          element.textContent = localized[kind];
      }''' + new_game[end:]
    start = new_game.index('    if (window.dendryUI.language) {', new_game.index('window.populateOptions ='))
    end = new_game.index('\n  };', start)
    new_game = new_game[:start] + '''    const choices = {de: "german", zh: "chinese", en: "english"};
    document.getElementById(choices[window.dendryUI.language] || "english").checked = true;''' + new_game[end:]
    for before, after in {
        'textContent = "Pause";': 'textContent = ui.language === "zh" ? "暂停" : "Pause";',
        'textContent = "Play";': 'textContent = ui.language === "zh" ? "播放" : "Play";',
        "window.alert('Polls are not available in historical mode.');":
            "window.alert(ui.language === 'zh' ? '历史模式下无法查看民调。' : 'Polls are not available in historical mode.');",
    }.items():
        new_game = replace(new_game, before, after)
    new_game = replace(new_game, '      return text;\n  };', r'''      if (ui?.language !== "zh" || typeof text !== "string") return text;
      const displayLabels = {
          "Decks - click a deck to draw a card.": "牌堆：点击即可抽牌。",
          "Hand - click a card to play.": "手牌：点击即可打出。",
          "Pinned cards - click a card to play.": "固定卡牌：点击即可打出。",
          "Hindenburg": "兴登堡", "Marx (Z)": "马克斯（中央党）",
          "Braun": "布劳恩", "Müller": "穆勒", "Brüning": "布吕宁",
          "Papen": "巴本", "Schleicher": "施莱彻",
          "Advisors - an action is available.": "顾问：可以采取一项行动。",
          "Advisors - next action available in 1 month.": "顾问：距离下次可行动还有 1 个月。",
          "Advisor cards - actions are only usable once per 6 months.": "顾问卡：每 6 个月可以行动一次。"
      };
      if (Object.hasOwn(displayLabels, text)) return displayLabels[text];
      const countdown = /^Advisors - next action available in (\d+) months\.$/.exec(text);
      return countdown ? "顾问：距离下次可行动还有 " + countdown[1] + " 个月。" : text;
  };''')
    bundle = bundle.replace(game, new_game.encode("utf8"), 1)
    core = replace(bundle.decode("utf8"), "i.convertJSONToGame(window.game.compiled,",
                   "i.convertJSONToGame(window.localizedInitialGame(window.game.compiled),")
    for label, variable in (("hand-description", "i"), ("deck-description", "n"), ("pinned-text-description", "n")):
        base = f'.addClass("{label}").text({variable})'
        core = replace(core, base, f'.addClass("{label}").text(window.displayText({variable}))')
    for original, localized in {
        "No save available.": "没有可用的存档。",
        "Game Over (reload to read again)": "游戏结束（重新载入可重读）",
        "Saved.": "已保存。", "Loaded.": "已读取。",
    }.items():
        core = core.replace(js(original), f'(window.dendryUI?.language==="zh"?{js(localized)}:{js(original)})')
    index_source = replace(index.decode("utf8"), '''                        <input type="radio" id="german" name="language" value="0" onclick="window.loadGerman();">
                    </td>''', '''                        <input type="radio" id="german" name="language" value="0" onclick="window.loadGerman();">
                    </td>
                    <td><label for="chinese">简体中文</label></td>
                    <td><input type="radio" id="chinese" name="language" value="zh" onclick="window.loadChinese();"></td>''')
    index_source = index_source.replace("Auto-0</td>", '<span class="slot-en">Auto-0</span><span lang="zh-CN" class="slot-zh">自动 0</span></td>')
    index_source = index_source.replace("Auto-1</td>", '<span class="slot-en">Auto-1</span><span lang="zh-CN" class="slot-zh">自动 1</span></td>')
    css += b'\n.slot-zh, html[lang="zh-CN"] .slot-en { display: none; }\nhtml[lang="zh-CN"] .slot-zh { display: inline; }\n'
    css += b'html[lang="zh-CN"] body, html[lang="zh-CN"] button { font-family: "Microsoft YaHei", "Noto Sans CJK SC", sans-serif; }\n'
    preload_source = preload.decode("utf8")
    for original, localized in {
        "Do you wish to restart the game? Progress will not be saved.": "要重新开始游戏吗？目前的进度将不会保存。",
        "Do you wish to exit the game? Progress will not be saved.": "要退出游戏吗？目前的进度将不会保存。",
        "Warning: cloud saves are different from local saves - overwrite local saves with cloud saves?": "云存档与本地存档不同。要用云存档覆盖本地存档吗？",
    }.items():
        preload_source = replace(preload_source, js(original),
                                 f'(window.dendryUI?.language === "zh" ? {js(localized)} : {js(original)})')
    return {"bundle.js": core.encode("utf8"), "game.js": new_game.encode("utf8"),
            "index.html": index_source.encode("utf8"), "preload.js": preload_source.encode("utf8"),
            "game.css": css}

def sha(data):
    return hashlib.sha256(data).hexdigest()

def read_asar(stream):
    _, total, _, length = struct.unpack("<4I", stream.read(16))
    return json.loads(stream.read(length)), 8 + total

def files(tree, prefix=""):
    for name, entry in tree.items():
        path = prefix + name
        if "files" in entry:
            yield from files(entry["files"], path + "/")
        elif "offset" in entry and not entry.get("unpacked"):
            yield path, entry

def build(source_path, output_path):
    with source_path.open("rb") as source:
        header, origin = read_asar(source)
        def fetch(name):
            entry = header["files"][name]
            source.seek(origin + int(entry["offset"]))
            return source.read(entry["size"])
        assert json.loads(fetch("package.json"))["version"] == EXPECTED_VERSION
        assert not any(name in header["files"] for name in ("game-zh.json", "LICENSE-zh.txt"))
        replacements = patch_ui(*(fetch(name) for name in ("bundle.js", "game.js", "index.html", "preload.js", "game.css")))
        replacements["game-zh.json"] = apply_translations(fetch("game.json"))
        replacements["LICENSE-zh.txt"] = (WORK / "LICENSE").read_bytes()
        for name in ("game-zh.json", "LICENSE-zh.txt"):
            header["files"][name] = {"offset": "0", "size": 0}
        offset = 0
        plan = []
        for name, entry in files(header["files"]):
            payload = replacements.get(name)
            old_offset, old_size = int(entry["offset"]), entry["size"]
            if payload is not None:
                block_size = entry.get("integrity", {}).get("blockSize", 4194304)
                entry["size"] = len(payload)
                entry["integrity"] = {"algorithm": "SHA256", "hash": sha(payload),
                                      "blockSize": block_size,
                                      "blocks": [sha(payload[i:i + block_size]) for i in range(0, len(payload), block_size)]}
            entry["offset"] = str(offset)
            offset += entry["size"]
            plan.append((name, old_offset, old_size, entry["size"], payload))
        header_bytes = json.dumps(header, ensure_ascii=False, separators=(",", ":")).encode("utf8")
        padding = (-len(header_bytes)) % 4
        with output_path.open("wb") as output:
            output.write(struct.pack("<4I", 4, len(header_bytes) + padding + 8,
                                     len(header_bytes) + padding + 4, len(header_bytes)))
            output.write(header_bytes + b"\0" * padding)
            for name, from_offset, size, _, payload in plan:
                if payload is None:
                    source.seek(origin + from_offset)
                    payload = source.read(size)
                    assert len(payload) == size, name
                output.write(payload)
        with output_path.open("rb") as output:
            built, origin_new = read_asar(output)
            for (name, entry), (_, from_offset, size, expected, payload) in zip(files(built["files"]), plan, strict=True):
                assert entry["size"] == expected
                output.seek(origin_new + int(entry["offset"]))
                if payload is None:
                    source.seek(origin + from_offset)
                    payload = source.read(size)
                assert output.read(expected) == payload, name

def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def apply_translations(original):
    game = json.loads(original)
    for path, translation in json.loads((WORK / "translations.json").read_bytes()):
        target = game
        for key in path[:-1]:
            target = target[key]
        assert isinstance(target[path[-1]], str) and isinstance(translation, str)
        target[path[-1]] = translation
    return json.dumps(game, ensure_ascii=False, separators=(",", ":")).encode("utf8")

def find_game():
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam") as key:
            steam = Path(winreg.QueryValueEx(key, "SteamPath")[0])
    except OSError:
        return None
    libraries = [steam]
    library_list = steam / "steamapps/libraryfolders.vdf"
    if library_list.is_file():
        for location in re.findall(r'"path"\s+"([^"]+)"', library_list.read_text(encoding="utf8")):
            libraries.append(Path(location.replace(chr(92) * 2, chr(92))))
    for library in libraries:
        game = library / "steamapps/common" / GAME_FOLDER
        if (game / "resources/app.asar").is_file():
            return game
    return None

def main():
    parser = argparse.ArgumentParser(description="Steam 1.5.0 简体中文补丁")
    parser.add_argument("--game-dir", type=Path, help="Steam 游戏安装目录")
    parser.add_argument("--restore", action="store_true", help="恢复 Steam 原版资源")
    args = parser.parse_args()
    game = args.game_dir or find_game()
    if not game:
        parser.error("找不到游戏，请使用 --game-dir 指定 Steam 游戏安装目录。")

    archive = game / "resources/app.asar"
    backup = archive.with_name("app.asar.zh-original")
    if not archive.is_file():
        parser.error(f"找不到游戏资源包 {archive}")
    current = digest(archive)
    if args.restore:
        if current == ORIGINAL_HASH:
            print("当前已是 Steam 原版。")
            return
        if current != PATCH_HASH or not backup.is_file() or digest(backup) != ORIGINAL_HASH:
            parser.error("找不到匹配的备份，或游戏已更新。可以通过 Steam 验证文件完整性恢复。")
    elif current == PATCH_HASH:
        print("简体中文补丁已安装。")
        return
    elif current != ORIGINAL_HASH:
        parser.error("这个资源包与补丁支持的 Windows Steam 1.5.0 构建不匹配。")
    elif backup.exists() and digest(backup) != ORIGINAL_HASH:
        parser.error("现有备份与当前游戏版本不匹配。")

    try:
        with tempfile.TemporaryDirectory(prefix="sdaah-zh-", dir=archive.parent) as directory:
            temporary = Path(directory) / "app.asar"
            if args.restore:
                shutil.copyfile(backup, temporary)
                assert digest(temporary) == ORIGINAL_HASH
            else:
                build(archive, temporary)
                assert digest(temporary) == PATCH_HASH
                if not backup.exists():
                    backup_copy = Path(directory) / "original.asar"
                    shutil.copyfile(archive, backup_copy)
                    assert digest(backup_copy) == ORIGINAL_HASH
                    os.replace(backup_copy, backup)
            if digest(archive) != current:
                parser.error("操作期间游戏文件发生变化，请关闭游戏与 Steam 更新后重试。")
            os.replace(temporary, archive)
    except PermissionError:
        parser.exit(1, "无法写入 Steam 游戏目录。请先关闭游戏，并确认目录有写入权限。\n")
    print("已恢复 Steam 原版。" if args.restore else "简体中文补丁已安装。")

if __name__ == "__main__":
    main()
