#!/usr/bin/env python3
"""Fetches the open dictionaries behind the Kanji tab and the pitch accent line, and derives the few
facts the app needs into scripts/content/dictionary.json, which is committed. The downloads go to
scripts/content/cache/, which git ignores. build_real.py then merges dictionary.json into
words.json through dictionary.py, so a rebuild never needs the network.

Sources (versions, licences and attribution lines are in Docs/langbang/exercise-v1/content.md):
- Kanjium accents.txt: pitch accent per word and reading
- KANJIDIC2: stroke count, classical radical number, newspaper frequency rank
- KanjiVG: the stroke paths, one SVG per kanji, pinned to one commit
- KRADFILE and KRADFILE2: which components a kanji is built from, read backwards for `partOf`
- JMdict (English): common words that use a kanji, for `examples`
- Python's unicodedata (the Unicode Character Database): the radical's character and its name

Usage: python3 scripts/content/fetch_dictionaries.py [--refresh]
--refresh downloads again even when a file is already in the cache.
"""
import gzip, json, re, subprocess, sys, unicodedata, zipfile
import xml.etree.ElementTree as ET
from pathlib import Path

import cards

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
CACHE = HERE / "cache"
OUT = HERE / "dictionary.json"
KANJIVG_COMMIT = "9b39713b8901dbd8ac7fc69d27935168e3e44553"
KANJIUM_COMMIT = "9ebca4589565c696e7c39e089e2e928ad65f678c"
FILES = {
    "accents.txt": f"https://raw.githubusercontent.com/mifunetoshiro/kanjium/{KANJIUM_COMMIT}/data/source_files/raw/accents.txt",
    "kanjidic2.xml.gz": "http://www.edrdg.org/kanjidic/kanjidic2.xml.gz",
    "JMdict_e.gz": "http://ftp.edrdg.org/pub/Nihongo/JMdict_e.gz",
    "kradzip.zip": "http://ftp.edrdg.org/pub/Nihongo/kradzip.zip",
}
SMALL = set("ゃゅょぁぃぅぇぉゎャュョァィゥェォヮ")
REFRESH = "--refresh" in sys.argv

def fetch(name, url):
    path = CACHE / name
    if REFRESH or not path.exists():
        # A plain client name, nothing about this project.
        subprocess.run(["curl", "-sSfL", "-A", "curl/8", "-o", str(path), url], check=True)
    return path

def plain(lemma):
    return re.sub(r"\{([^|}]*)\|[^}]*\}", r"\1", lemma)

def reading(lemma):
    return re.sub(r"\{[^|}]*\|([^}]*)\}", r"\1", lemma)

def morae(kana):
    out = []
    for ch in kana:
        if ch in SMALL and out:
            out[-1] += ch
        else:
            out.append(ch)
    return out

def is_kanji(c):
    return "一" <= c <= "鿿"

def pitch(words):
    """word id to {morae, drop}, for card words. A word matches the accents.txt line with its
    written form and reading when there is exactly one such line. A word written in kana only
    (かわいい, which Kanjium files under 可愛い) matches by reading, and only when every line with
    that reading gives the same accent, so a homophone never lends its accent. A line with several
    accents gives its first, which Kanjium lists as the commonest. Particles and the copula are left
    out, since a kana line such as は is a different word (歯, 葉)."""
    exact, by_reading = {}, {}
    for line in fetch("accents.txt", FILES["accents.txt"]).read_text().splitlines():
        parts = line.split("\t")
        if len(parts) == 3:
            key = (parts[0], parts[1] or parts[0])
            first = parts[2].split(",")[0]
            exact.setdefault(key, []).append(first)
            by_reading.setdefault(key[1], set()).add(first)
    out = {}
    for w in words:
        written, kana = plain(w["lemma"]), reading(w["lemma"])
        if not cards.has_card(w):
            continue
        if len(exact.get((written, kana), [])) == 1:
            drop = exact[(written, kana)][0]
        elif written == kana and len(by_reading.get(kana, ())) == 1:
            drop = next(iter(by_reading[kana]))
        else:
            continue
        m = morae(kana)
        if drop.isdigit() and 0 <= int(drop) <= len(m):
            out[w["id"]] = {"morae": m, "drop": int(drop)}
    return out

def radical(number):
    """The classical (Kangxi) radical's character and its Unicode name: 85 gives 水, "water"."""
    sign = chr(0x2F00 + number - 1)
    name = unicodedata.name(sign).removeprefix("KANGXI RADICAL ").lower()
    return {"char": unicodedata.normalize("NFKC", sign), "meaning": name}

def kanjidic():
    facts = {}
    with gzip.open(fetch("kanjidic2.xml.gz", FILES["kanjidic2.xml.gz"])) as f:
        root = ET.parse(f).getroot()
    version = root.findtext("header/database_version"), root.findtext("header/date_of_creation")
    for ch in root.iter("character"):
        literal = ch.findtext("literal")
        entry = {"strokes": int(ch.findtext("misc/stroke_count"))}
        rad = ch.find("radical/rad_value[@rad_type='classical']")
        if rad is not None:
            entry["radical"] = radical(int(rad.text))
        if ch.findtext("misc/freq"):
            entry["frequency"] = int(ch.findtext("misc/freq"))
        facts[literal] = entry
    return facts, version

def stroke_paths(char):
    name = f"{ord(char):05x}.svg"
    path = fetch(f"kanjivg-{name}", f"https://raw.githubusercontent.com/KanjiVG/kanjivg/{KANJIVG_COMMIT}/kanji/{name}")
    found = re.findall(r'<path id="kvg:[0-9a-f]+-s(\d+)"[^>]*\sd="([^"]+)"', path.read_text())
    return [d for _, d in sorted(found, key=lambda p: int(p[0]))]

def users(targets, facts):
    """For each target kanji, up to six kanji whose KRADFILE components include it, commonest first
    by KANJIDIC2 frequency. Kanji with no frequency rank are left out."""
    built = {}
    with zipfile.ZipFile(fetch("kradzip.zip", FILES["kradzip.zip"])) as z:
        for name in ("kradfile", "kradfile2"):
            for line in z.read(name).decode("euc_jis_2004", errors="replace").splitlines():
                if line.startswith("#") or " : " not in line:
                    continue
                kanji, parts = line.split(" : ", 1)
                built[kanji.strip()] = set(parts.split())
    out = {}
    for t in targets:
        hits = [k for k, parts in built.items() if t in parts and k != t and facts.get(k, {}).get("frequency")]
        out[t] = sorted(hits, key=lambda k: facts[k]["frequency"])[:6]
    return out

def jmdict_examples(targets, skip):
    """For each target kanji, up to five common JMdict words written with it, commonest first by
    their nf rank (news frequency bands of 500 words), then shortest. `skip` holds words the app
    already has, which dictionary.py puts first."""
    best = {t: [] for t in targets}
    with gzip.open(fetch("JMdict_e.gz", FILES["JMdict_e.gz"])) as f:
        for _, entry in ET.iterparse(f):
            if entry.tag != "entry":
                continue
            k = entry.find("k_ele")
            r = entry.find("r_ele")
            gloss = entry.findtext("sense/gloss")
            if k is None or r is None or not gloss:
                entry.clear()
                continue
            word = k.findtext("keb")
            pri = [p.text for p in k.findall("ke_pri")]
            nf = next((int(p[2:]) for p in pri if p.startswith("nf")), None)
            if nf is not None and word not in skip and len(word) > 1:
                for t in set(word) & targets:
                    best[t].append((nf, len(word), word, r.findtext("reb"), gloss))
            entry.clear()
    return {t: [{"word": w, "reading": rd, "meaning": g} for _, _, w, rd, g in sorted(hits)[:5]]
            for t, hits in best.items()}

def main():
    CACHE.mkdir(exist_ok=True)
    words = json.loads((ROOT / "LangBang/Resources/Content/words.json").read_text())
    targets = {c for w in words for k in w.get("kanji", []) for c in k["char"] if is_kanji(c)}
    facts, version = kanjidic()
    part_of = users(targets, facts)
    examples = jmdict_examples(targets, {plain(w["lemma"]) for w in words})
    kanji = {}
    for c in sorted(targets):
        entry = dict(facts.get(c, {}))
        paths = stroke_paths(c)
        if paths and len(paths) == entry.get("strokes"):
            entry["strokePaths"] = paths
        elif paths:
            print(f"{c}: KanjiVG has {len(paths)} strokes, KANJIDIC2 {entry.get('strokes')}; strokePaths left out")
        entry["partOf"] = part_of[c]
        entry["jmdictExamples"] = examples[c]
        kanji[c] = entry
    out = {"kanjidic2": {"databaseVersion": version[0], "created": version[1]},
           "kanjivgCommit": KANJIVG_COMMIT, "kanjiumCommit": KANJIUM_COMMIT,
           "pitch": pitch(words), "kanji": kanji}
    OUT.write_text(json.dumps(out, ensure_ascii=False, indent=1) + "\n")
    print(f"{len(out['pitch'])} words with pitch, {len(kanji)} kanji, written to {OUT.relative_to(ROOT)}")

main()
