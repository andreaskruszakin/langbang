#!/usr/bin/env python3
"""Checks the content bundle the app reads (LangBang/Resources/Content) against the rules in
Docs/langbang/exercise-v1/PLAN.md, "Data". Run it after build_real.py and before every merge that
touches content: python3 scripts/content/check_content.py. It prints one line per problem and exits
1 when there is any, so it can stand in for CI.

What it checks:
- the keys the app on main already decodes are all still there, with the same types
- every token with a word has `romaji` and a `gloss` of 14 characters at most, and a `form` has a
  label and a rule
- every word has `definitionJa` and `kanji`, and every kanji in a lemma has an entry
- `width` and `height` match the mp4 (ffprobe), and are 720 by 1280 or 1280 by 720
- `lines` cover every token once, in order
- `pos` comes from the one list below
- clips' credits are complete and under a licence the app may use
- study.json names six placement words, commonest first
- every word a card can show has a `cardKind` from the seven in cards.py, and an `art` names an
  icon-<art>.imageset in the app's assets
- a `pitch` spells the word's reading in its morae and falls within them; a kanji's `strokePaths`
  has one path per stroke
- a line's `grammar` parts sit inside the line, in order, and cover each of its tokens once; the
  summary is 120 characters at most, a note 140, a label two to four words
It ends with the coverage of the dictionary keys and the size of words.json and clips.json, before
(on origin/main) and now.
"""
import json, re, subprocess, sys
from pathlib import Path

import cards

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "LangBang/Resources/Content"
ICONS = ROOT / "LangBang/Resources/Assets.xcassets/Icons"
VOICE = ROOT / "LangBang/Resources/Voice"

POS = {
    "noun", "proper noun", "pronoun", "noun, suru verb", "noun, adverb", "suru verb",
    "verb (godan)", "verb (ichidan)", "verb (irregular)", "i-adjective", "na-adjective",
    "adverb", "pre-noun", "particle", "copula", "auxiliary", "conjunction", "interjection",
}
LICENCES = {"CC BY 3.0", "CC BY 4.0", "CC BY-SA 3.0", "CC BY-SA 4.0", "CC0"}
SHAPES = {(720, 1280), (1280, 720)}
ROMAJI = re.compile(r"^[A-Za-zāīūēōĀĪŪĒŌ' \-]+$")

problems = []
def fail(where, what):
    problems.append(f"{where}: {what}")

def probe(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=codec_type,width,height",
                          "-show_entries", "format=duration", "-of", "json", str(path)],
                         capture_output=True, text=True)
    if out.returncode:
        return None
    return json.loads(out.stdout)

def kanji_of(lemma):
    written = re.sub(r"\{([^|}]*)\|[^}]*\}", r"\1", lemma)
    return [c for c in dict.fromkeys(written) if "一" <= c <= "鿿"]

def check_words(words):
    ids = set()
    for w in words:
        at = f"word {w.get('id')}"
        for key, kind in (("id", str), ("lemma", str), ("romaji", str), ("meanings", list),
                          ("pos", str), ("band", int)):
            if not isinstance(w.get(key), kind):
                fail(at, f"`{key}` is missing or not a {kind.__name__}")
        if w.get("id") in ids:
            fail(at, "id is used twice")
        ids.add(w.get("id"))
        if not 1 <= w.get("band", 0) <= 6:
            fail(at, f"band {w.get('band')} is outside 1 to 6")
        if w.get("pos") not in POS:
            fail(at, f"pos {w.get('pos')!r} is not in the list")
        if not w.get("definitionJa"):
            fail(at, "no definitionJa")
        if not isinstance(w.get("kanji"), list):
            fail(at, "no kanji list")
        else:
            have = {k.get("char") for k in w["kanji"]}
            for c in kanji_of(w.get("lemma", "")):
                if c not in have:
                    fail(at, f"kanji {c} in the lemma has no entry")
            for k in w["kanji"]:
                if not (k.get("meaning") and isinstance(k.get("on"), list) and isinstance(k.get("kun"), list)):
                    fail(at, f"kanji entry {k.get('char')} needs meaning, on and kun")
        if "grammar" in w and not isinstance(w["grammar"], str):
            fail(at, "grammar is not a string")
        check_card(at, w)
        check_pitch(at, w)
        for k in w.get("kanji", []) if isinstance(w.get("kanji"), list) else []:
            if "strokePaths" in k and len(k["strokePaths"]) != k.get("strokes"):
                fail(at, f"kanji {k.get('char')} has {len(k['strokePaths'])} strokePaths for {k.get('strokes')} strokes")
    return {w["id"]: w for w in words if "id" in w}

def check_card(at, w):
    kind = w.get("cardKind")
    if kind is None and isinstance(w.get("pos"), str) and cards.has_card(w):
        fail(at, "a card word with no cardKind")
    if kind is not None and kind not in cards.KINDS:
        fail(at, f"cardKind {kind!r} is not one of {', '.join(cards.KINDS)}")
    if "art" in w and not (ICONS / f"icon-{w['art']}.imageset").is_dir():
        fail(at, f"art {w['art']!r} has no icon-{w['art']}.imageset")

def reading(lemma):
    return re.sub(r"\{[^|}]*\|([^}]*)\}", r"\1", lemma)

def check_pitch(at, w):
    p = w.get("pitch")
    if p is None:
        return
    morae = p.get("morae") or []
    if "".join(morae) != reading(w.get("lemma", "")):
        fail(at, f"pitch morae {''.join(morae)} do not spell the reading {reading(w.get('lemma', ''))}")
    if not isinstance(p.get("drop"), int) or not 0 <= p["drop"] <= len(morae):
        fail(at, f"pitch drop {p.get('drop')} is outside 0 to {len(morae)}")

def check_grammar(at, line):
    g = line.get("grammar")
    if g is None:
        return
    if not g.get("summary") or len(g["summary"]) > 120:
        fail(at, f"grammar summary is missing or over 120 characters: {g.get('summary')!r}")
    covered = line.get("from", 0)
    for part in g.get("parts", []):
        a, b = part.get("from"), part.get("to")
        if a != covered or not isinstance(b, int) or b <= a or b > line.get("to", 0):
            fail(at, f"grammar part {a} to {b} overlaps, leaves a gap or leaves the line {line.get('from')} to {line.get('to')}")
        covered = b if isinstance(b, int) else covered
        if not 2 <= len(str(part.get("label", "")).split()) <= 4:
            fail(at, f"grammar label {part.get('label')!r} is not two to four words")
        if not part.get("note") or len(part["note"]) > 140:
            fail(at, f"grammar note is missing or over 140 characters: {part.get('note')!r}")
    if covered != line.get("to"):
        fail(at, f"grammar parts end at token {covered}, the line ends at {line.get('to')}")

def check_clips(clips, words, sources):
    seen = set()
    for clip in clips:
        at = clip.get("id", "?")
        for key, kind in (("id", str), ("topic", str), ("english", str), ("newWord", str),
                          ("duration", (int, float)), ("video", str), ("glyph", str), ("voice", str),
                          ("tokens", list), ("width", int), ("height", int)):
            if not isinstance(clip.get(key), kind):
                fail(at, f"`{key}` is missing or the wrong type")
        if at in seen:
            fail(at, "id is used twice")
        seen.add(at)
        tokens = clip.get("tokens", [])
        if not any(t.get("word") == clip.get("newWord") for t in tokens):
            fail(at, f"newWord {clip.get('newWord')} is not in its tokens")
        last = 0.0
        for i, t in enumerate(tokens):
            tat = f"{at} token {i} {t.get('text')}"
            if not isinstance(t.get("text"), str) or not isinstance(t.get("start"), (int, float)) \
                    or not isinstance(t.get("end"), (int, float)):
                fail(tat, "needs text, start and end")
                continue
            if t["start"] < last - 1e-6 or t["end"] < t["start"] or t["end"] > clip.get("duration", 0) + 1e-6:
                fail(tat, f"timing {t['start']} to {t['end']} is out of order or past the clip's end")
            last = t["start"]
            if not t.get("word"):
                continue
            if t["word"] not in words:
                fail(tat, f"word {t['word']} is not in words.json")
            if not t.get("romaji") or not ROMAJI.match(t["romaji"]):
                fail(tat, f"romaji {t.get('romaji')!r} is missing or has characters outside Hepburn")
            gloss = t.get("gloss")
            if not gloss:
                fail(tat, "no gloss")
            elif len(gloss) > 14:
                fail(tat, f"gloss {gloss!r} is {len(gloss)} characters, over 14")
            if "form" in t and not (t["form"].get("label") and t["form"].get("rule")):
                fail(tat, "form needs a label and a rule")
        lines = clip.get("lines")
        if lines is not None:
            at_token = 0
            for line in lines:
                if not line.get("english"):
                    fail(at, "a line has no english")
                if line.get("from") != at_token or not line.get("to", 0) > line.get("from", 0):
                    fail(at, f"line {line.get('from')} to {line.get('to')} leaves a gap or overlaps")
                at_token = line.get("to", at_token)
            if at_token != len(tokens):
                fail(at, f"lines end at token {at_token}, the clip has {len(tokens)}")
            if not 1 <= len(lines) <= 3:
                fail(at, f"{len(lines)} lines, a clip has one to three")
            for line in lines:
                check_grammar(at, line)
        video = OUT / "Clips" / clip.get("video", "")
        info = probe(video)
        if not info:
            fail(at, f"cannot read {video.name}")
        else:
            streams = info["streams"]
            v = next((s for s in streams if s["codec_type"] == "video"), {})
            if not any(s["codec_type"] == "audio" for s in streams):
                fail(at, "the mp4 has no sound")
            if (v.get("width"), v.get("height")) != (clip.get("width"), clip.get("height")):
                fail(at, f"width and height say {clip.get('width')}x{clip.get('height')}, "
                         f"the mp4 is {v.get('width')}x{v.get('height')}")
            if (v.get("width"), v.get("height")) not in SHAPES:
                fail(at, f"the mp4 is {v.get('width')}x{v.get('height')}, not portrait or landscape")
            length = float(info["format"]["duration"])
            if abs(length - clip.get("duration", 0)) > 0.15:
                fail(at, f"duration says {clip.get('duration')}, the mp4 runs {length:.2f}")
        src = sources.get(at)
        if not src:
            fail(at, "not in content/real.source.json")
        else:
            for key in ("speaker", "author", "licence", "licenceURL", "sourceURL"):
                if not src.get(key):
                    fail(at, f"credit `{key}` is missing")
            if src.get("licence") not in LICENCES:
                fail(at, f"licence {src.get('licence')!r} is not CC BY, CC BY-SA or CC0")
            if not str(src.get("sourceURL", "")).startswith("https://commons.wikimedia.org/wiki/File:"):
                fail(at, "sourceURL is not a Commons file page")

def check_study(study, words):
    placement = study.get("placement", {})
    questions = placement.get("questions", [])
    if len(questions) != 6:
        fail("study.json", f"{len(questions)} placement words, the plan asks for six")
    bands = [words[q]["band"] for q in questions if q in words]
    for q in questions:
        if q not in words:
            fail("study.json", f"placement word {q} is not in words.json")
    if bands != sorted(bands):
        fail("study.json", f"placement words are not commonest first: bands {bands}")
    if not isinstance(placement.get("defaultResult"), int) or not 0 <= placement["defaultResult"] <= 6:
        fail("study.json", "defaultResult is not a band from 0 to 6")

def size_on_main(name):
    out = subprocess.run(["git", "-C", str(ROOT), "cat-file", "-s", f"origin/main:LangBang/Resources/Content/{name}"],
                         capture_output=True, text=True)
    return int(out.stdout) if out.returncode == 0 else None

def coverage(clips, words):
    card = [w for w in words.values() if cards.has_card(w)]
    kanji = {k["char"]: k for w in words.values() for k in w.get("kanji", [])}
    lines = [l for c in clips for l in (c.get("lines") or [{}])]
    print(f"pitch on {sum('pitch' in w for w in card)} of {len(card)} card words")
    for key in ("strokes", "radical", "frequency", "strokePaths", "examples", "partOf"):
        have = sum(1 for k in kanji.values() if k.get(key) not in (None, []))
        print(f"{key} on {have} of {len(kanji)} kanji")
    print(f"grammar on {sum('grammar' in l for l in lines)} of {len(lines)} lines")
    for name in ("words.json", "clips.json"):
        before, now = size_on_main(name), (OUT / name).stat().st_size
        print(f"{name}: {before if before is not None else '?'} bytes on origin/main, {now} now")

def short_meaning(w):
    """The cut `Word.shortMeaning` makes: the feed label, else the first sense up to a comma or bracket."""
    if w.get("gloss"):
        return w["gloss"]
    first = (w.get("meanings") or [""])[0]
    return first.split("(")[0].split(",")[0].strip()

def check_voice(clips, words):
    """Every word the card or the dictionary can say has its recording in voice.json and on disk.
    English lines that start with a bracket, such as "(who)", are left to the system voice."""
    path = OUT / "voice.json"
    if not path.exists():
        fail("voice.json", "missing; run scripts/content/voice_words.py")
        return
    voice = json.loads(path.read_text())
    said = {("ja", reading(w["lemma"])) for w in words.values()}
    said |= {("en", short_meaning(w)) for w in words.values()}
    for clip in clips:
        for t in clip["tokens"]:
            if t.get("word"):
                said.add(("ja", reading(t["text"])))
                said.add(("en", t.get("gloss") or ""))
    said = {(lang, line) for lang, line in said if line and not line.startswith("(")}
    for lang, line in sorted(said):
        name = voice.get(lang, {}).get(line)
        if not name or not (VOICE / f"{name}.m4a").exists():
            fail(f"voice {lang}", f"{line!r} has no recording")
    print(f"voice: {len(said)} lines the app can say, in {voice.get('credit', '?')}")

def main():
    clips = json.loads((OUT / "clips.json").read_text())["clips"]
    words = check_words(json.loads((OUT / "words.json").read_text()))
    sources = {c["id"]: c for c in json.loads((ROOT / "content/real.source.json").read_text())["clips"]}
    check_clips(clips, words, sources)
    check_study(json.loads((OUT / "study.json").read_text()), words)
    landscape = sum(1 for c in clips if c.get("width", 0) > c.get("height", 0))
    multi = sum(1 for c in clips if len(c.get("lines") or [1]) > 1)
    tokens = sum(1 for c in clips for t in c["tokens"] if t.get("word"))
    print(f"{len(clips)} clips ({landscape} landscape, {multi} with two or three lines), "
          f"{tokens} word tokens, {len(words)} words")
    coverage(clips, words)
    check_voice(clips, words)
    for p in problems:
        print("FAIL", p)
    print("check_content: " + ("passed" if not problems else f"{len(problems)} problems"))
    sys.exit(1 if problems else 0)

main()
