"""Merges the dictionary data into the bundle on every build_real.py run:
- words.json: `pitch` on a word, and on each kanji entry `strokes`, `radical`, `frequency`,
  `strokePaths`, `examples` and `partOf`, all from scripts/content/dictionary.json, which
  fetch_dictionaries.py derives from Kanjium, KANJIDIC2, KanjiVG, KRADFILE and JMdict
- clips.json: `grammar` on every line, from scripts/content/grammar.json. A clip with no `lines`
  gets one line over all its tokens with the clip's own English, which is what the app's
  `Clip.sentenceLines` already shows for it, so nothing on screen changes.
"""
import json, re
from pathlib import Path

HERE = Path(__file__).resolve().parent
KANJI_KEYS = ("strokes", "radical", "frequency", "strokePaths", "partOf")

def plain(lemma):
    return re.sub(r"\{([^|}]*)\|[^}]*\}", r"\1", lemma)

def reading(lemma):
    return re.sub(r"\{[^|}]*\|([^}]*)\}", r"\1", lemma)

def meaning(word):
    return word.get("gloss") or word["meanings"][0]

def apply_words(words):
    data = json.loads((HERE / "dictionary.json").read_text())
    for word in words:
        if word["id"] in data["pitch"]:
            word["pitch"] = data["pitch"][word["id"]]
        for entry in word.get("kanji", []):
            facts = data["kanji"].get(entry["char"], {})
            entry.update({k: facts[k] for k in KANJI_KEYS if k in facts})
            # Other words in the app first, since the learner may meet them, then JMdict's commonest.
            ours = [{"word": plain(w["lemma"]), "reading": reading(w["lemma"]), "meaning": meaning(w)}
                    for w in words if w is not word and entry["char"] in plain(w["lemma"])]
            examples = (ours + facts.get("jmdictExamples", []))[:3]
            if examples:
                entry["examples"] = examples
    return words

def apply_clips(clips):
    grammar = json.loads((HERE / "grammar.json").read_text())
    for clip in clips:
        notes = grammar.get(clip["id"])
        if not notes:
            continue
        if not clip.get("lines"):
            clip["lines"] = [{"english": clip["english"], "from": 0, "to": len(clip["tokens"])}]
        for line, note in zip(clip["lines"], notes):
            line["grammar"] = {"summary": note["summary"],
                               "parts": [{"from": a, "to": b, "label": label, "note": text}
                                         for a, b, label, text in note["parts"]]}
    return clips
