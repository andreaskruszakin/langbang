"""Drafts Hepburn romaji (with macrons) from a token's furigana markup, for a person to review.

Used when a new clip is added: python3 scripts/content/kana.py "{思|おも}います" prints a draft.
The output is a first guess only: long vowels
across a word boundary (思う is omou, not omō) and particles (は said as wa) need a human eye, which
is why the source files store the reviewed romaji rather than computing it at build time.
"""
import re

BASE = {
 "あ":"a","い":"i","う":"u","え":"e","お":"o","か":"ka","き":"ki","く":"ku","け":"ke","こ":"ko",
 "さ":"sa","し":"shi","す":"su","せ":"se","そ":"so","た":"ta","ち":"chi","つ":"tsu","て":"te","と":"to",
 "な":"na","に":"ni","ぬ":"nu","ね":"ne","の":"no","は":"ha","ひ":"hi","ふ":"fu","へ":"he","ほ":"ho",
 "ま":"ma","み":"mi","む":"mu","め":"me","も":"mo","や":"ya","ゆ":"yu","よ":"yo",
 "ら":"ra","り":"ri","る":"ru","れ":"re","ろ":"ro","わ":"wa","を":"o","ん":"n",
 "が":"ga","ぎ":"gi","ぐ":"gu","げ":"ge","ご":"go","ざ":"za","じ":"ji","ず":"zu","ぜ":"ze","ぞ":"zo",
 "だ":"da","ぢ":"ji","づ":"zu","で":"de","ど":"do","ば":"ba","び":"bi","ぶ":"bu","べ":"be","ぼ":"bo",
 "ぱ":"pa","ぴ":"pi","ぷ":"pu","ぺ":"pe","ぽ":"po","ぁ":"a","ぃ":"i","ぅ":"u","ぇ":"e","ぉ":"o","ゔ":"vu",
}
YOON = {"ゃ":"a","ゅ":"u","ょ":"o"}
MACRON = {"a":"ā","i":"ī","u":"ū","e":"ē","o":"ō"}

def to_hira(s):
    return "".join(chr(ord(c) - 0x60) if "ァ" <= c <= "ヶ" else c for c in s)

def reading(markup):
    """The kana a token is said with: {漢字|かんじ} becomes かんじ."""
    return re.sub(r"\{[^|}]*\|([^}]*)\}", r"\1", markup)

def romaji(markup):
    kana = to_hira(reading(markup)).replace("・", " ")
    out, i = [], 0
    while i < len(kana):
        c = kana[i]
        nxt = kana[i + 1] if i + 1 < len(kana) else ""
        if c == "っ":
            out.append("*"); i += 1; continue
        if c == "ー":
            if out and out[-1][-1] in MACRON: out[-1] = out[-1][:-1] + MACRON[out[-1][-1]]
            i += 1; continue
        if nxt in YOON and c in BASE:
            stem = BASE[c][:-1]
            syl = (stem if stem in ("sh", "ch", "j") else stem + "y") + YOON[nxt]; i += 2
        elif nxt and nxt in "ぁぃぅぇぉ" and c in BASE:
            syl = BASE[c][:-1] + BASE[nxt]; i += 2
        elif c in BASE:
            syl = BASE[c]; i += 1
        else:
            syl = c; i += 1
        if out and out[-1] == "*":
            out[-1] = ("t" if syl.startswith("ch") else syl[0])
        # ou and uu become ō and ū; oo stays a draft guess for a person to check
        if out and syl in ("u",) and out[-1][-1] in "ou":
            out[-1] = out[-1][:-1] + MACRON[out[-1][-1]]; continue
        if out and out[-1] == "n" and syl[0] in "aiueoy":
            out[-1] = "n'"
        out.append(syl)
    return "".join(out).replace("*", "")

if __name__ == "__main__":
    import sys
    for arg in sys.argv[1:]:
        print(arg, romaji(arg))
