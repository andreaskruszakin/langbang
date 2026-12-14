#!/usr/bin/env python3
"""Builds the app's clip bundle from real people only (real-*). The voiced sample clips that
build_clips.py makes are left out of the feed since 08-12-2026; their topics list stays.

Inputs:  content/real.source.json (one to three spoken lines per clip, cut from a freely licensed
         Wikimedia Commons video, with hand-checked tokens and timings),
         content/words.source.json (the dictionary, which holds the words these clips add) and
         content/kanji.source.json (one entry per kanji used in a lemma).
Outputs: the clips in LangBang/Resources/Content/clips.json, a fresh words.json and study.json,
         and with --video the Clips/real-*.mp4 files. Each word gains the card keys from cards.py, and
         dictionary.py adds pitch, kanji details and each line's grammar.

A source token is [text, word id or null, role or null, start, end, optional meaningHere,
optional {romaji, gloss, form}], with times in seconds from the start of the cut. `start` is the
cut's offset into the Commons video. A clip's optional `lines` split its tokens into spoken lines.
`width` and `height` are read off the rendered mp4, so they always match the file.
It keeps the topics already in clips.json and replaces every clip, so re-running never duplicates one.
--video cuts each clip from its Commons transcode (one request at a time) and keeps the sound:
a portrait clip is cropped 9:16 on the speaker's face to 720 by 1280, a clip with
`"landscape": true` keeps the whole 16:9 frame at 1280 by 720. --only=real-3,real-4 limits the
cutting to those clips. Usage: python3 scripts/content/build_real.py [--video [--only=ids]]
"""
import json, re, subprocess, sys, time
from pathlib import Path

import cards, dictionary

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "LangBang/Resources/Content"
USER_AGENT = "langbang-demo/0.1"

def from_top(clip):
    """Input seeking is fast, but a few Commons VP9 transcodes fail to decode from a seek near
    their first keyframes, so a clip in the first ten seconds decodes from the top and is cut by
    trim filters. The trim restarts the timestamps at zero, so the fades land on the clip, not on
    the source's first seconds."""
    return clip["start"] < 10

def seek(clip):
    if from_top(clip):
        return ["-i", clip["derivativeURL"], "-t", str(clip["duration"])]
    return ["-ss", str(clip["start"]), "-i", clip["derivativeURL"], "-t", str(clip["duration"])]

def render(clip, dest):
    crop = clip["crop"]
    size = "1280:720" if clip.get("landscape") else "720:1280"
    top = from_top(clip)
    vf = (f"trim=start={clip['start']},setpts=PTS-STARTPTS," if top else "") + \
         (f"crop={crop['w']}:{crop['h']}:{crop['x']}:{crop['y']}," if crop else "") + \
         f"scale={size}:flags=lanczos,setsar=1,fps=30,format=yuv420p"
    fade_out = clip["duration"] - 0.15
    af = (f"atrim=start={clip['start']},asetpts=PTS-STARTPTS," if top else "") + \
         f"afade=t=in:d=0.06,afade=t=out:st={fade_out:.2f}:d=0.15,aresample=44100"
    cmd = ["ffmpeg", "-v", "error", "-y", "-user_agent", USER_AGENT,
           "-nostdin", *seek(clip),
           "-vf", vf, "-af", af, "-ac", "2",
           "-c:v", "libx264", "-profile:v", "high", "-crf", "26", "-preset", "slow",
           "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", str(dest)]
    for attempt in range(5):  # Commons answers bursts with 429s, so wait and retry
        if subprocess.run(cmd).returncode == 0:
            return
        time.sleep(60)
    sys.exit(f"could not cut {clip['id']}")

def frame_size(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                          "stream=width,height", "-of", "csv=p=0", str(path)],
                         capture_output=True, text=True, check=True).stdout
    width, height = out.strip().split(",")
    return int(width), int(height)

def kanji_of(lemma):
    written = re.sub(r"\{([^|}]*)\|[^}]*\}", r"\1", lemma)
    return [c for c in dict.fromkeys(written) if "\u4e00" <= c <= "\u9fff"]

def build_words(words, kanji):
    for word in words:
        word["kanji"] = [{"char": c, **kanji[c]} for c in kanji_of(word["lemma"]) if c in kanji]
    return dictionary.apply_words(cards.apply(words))

def main():
    source = json.loads((ROOT / "content/real.source.json").read_text())["clips"]
    words = json.loads((ROOT / "content/words.source.json").read_text())
    kanji = json.loads((ROOT / "content/kanji.source.json").read_text())
    study = json.loads((ROOT / "content/study.source.json").read_text())
    known = {w["id"] for w in words}
    only = next((a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")), None)
    bundle = json.loads((OUT / "clips.json").read_text())

    real = []
    for clip in source:
        tokens = []
        for text, word, role, start, end, *rest in clip["tokens"]:
            if word and word not in known:
                sys.exit(f"{clip['id']}: {word} is missing from words.source.json")
            meaning = [r for r in rest if isinstance(r, str)]
            extra = next((r for r in rest if isinstance(r, dict)), {})
            token = {"text": text, "start": start, "end": end}
            if word: token["word"] = word
            if role: token["role"] = role
            if meaning: token["meaningHere"] = meaning[0]
            token.update(extra)
            tokens.append(token)
        video = OUT / "Clips" / f"{clip['id']}.mp4"
        if "--video" in sys.argv and (not only or clip["id"] in only):
            render(clip, video)
            time.sleep(3)
        width, height = frame_size(video)
        out = {"id": clip["id"], "topic": clip["topic"], "english": clip["en"],
               "newWord": clip["target"], "duration": clip["duration"],
               "video": f"{clip['id']}.mp4", "glyph": clip["glyph"],
               "voice": f"{clip['speaker']}, {clip['author']}, {clip['licence']} (Wikimedia Commons)",
               "width": width, "height": height}
        if "lines" in clip: out["lines"] = clip["lines"]
        out["tokens"] = tokens
        real.append(out)
        print(clip["id"], clip["duration"], "".join(t["text"] for t in tokens))

    bundle["clips"] = dictionary.apply_clips(real)
    (OUT / "clips.json").write_text(json.dumps(bundle, ensure_ascii=False, indent=1))
    (OUT / "words.json").write_text(json.dumps(build_words(words, kanji), ensure_ascii=False, indent=1))
    (OUT / "study.json").write_text(json.dumps(study, ensure_ascii=False, indent=1))

main()
