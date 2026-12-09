"""Reads and writes the hand-edited source files in content/ in the layout people edit them in:
one token per line in real.source.json, one word per line in words.source.json. Scripts that
change a source file go through here so a diff shows only what changed."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CLIPS = ROOT / "content/real.source.json"
WORDS = ROOT / "content/words.source.json"
KANJI = ROOT / "content/kanji.source.json"

def load(path):
    return json.loads(Path(path).read_text())

def dump_clips(src):
    """Indented JSON with each token kept on one line."""
    lines = []
    for clip in src["clips"]:
        head = {k: v for k, v in clip.items() if k != "tokens"}
        body = json.dumps(head, ensure_ascii=False, indent=1)[:-2]
        tokens = ",\n".join("   " + json.dumps(t, ensure_ascii=False) for t in clip["tokens"])
        lines.append(body + ',\n "tokens": [\n' + tokens + "\n ]\n}")
    text = '{\n "clips": [\n' + ",\n".join(lines) + "\n ]\n}\n"
    json.loads(text)
    CLIPS.write_text(text)

def dump_kanji(kanji):
    """One kanji per line."""
    KANJI.write_text("{\n" + ",\n".join(f" {json.dumps(c, ensure_ascii=False)}: {json.dumps(v, ensure_ascii=False)}" for c, v in kanji.items()) + "\n}\n")

def dump_words(words):
    WORDS.write_text("[\n" + ",\n".join("  " + json.dumps(w, ensure_ascii=False) for w in words) + "\n]\n")
