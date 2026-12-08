#!/usr/bin/env python3
"""Adds the real-people clips (real-*) to the app's clip bundle.

Inputs:  content/real.source.json (one spoken sentence per clip, cut from a freely licensed
         Wikimedia Commons video, with hand-checked tokens and timings) and
         content/words.source.json (the dictionary, which holds the words these clips add).
Outputs: real-* clips in LangBang/Resources/Content/clips.json, a fresh words.json, and with
         --video the Clips/real-*.mp4 files.

A source token is [text, word id or null, role or null, start, end, optional meaningHere], with
times in seconds from the start of the cut. `start` is the cut's offset into the Commons video.
Run it after build_clips.py, which rewrites clips.json without the real clips. Re-running
replaces every real-* clip in place, so it never duplicates one.
--video cuts each clip from its Commons transcode (one request at a time), crops 9:16 on the
speaker's face and keeps the sound. Usage: python3 scripts/content/build_real.py [--video]
"""
import json, subprocess, sys, time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "LangBang/Resources/Content"
USER_AGENT = "langbang-demo/0.1"

def render(clip, dest):
    crop = clip["crop"]
    vf = (f"crop={crop['w']}:{crop['h']}:{crop['x']}:{crop['y']}," if crop else "") + \
         "scale=720:1280:flags=lanczos,setsar=1,fps=30,format=yuv420p"
    fade_out = clip["duration"] - 0.15
    af = f"afade=t=in:d=0.06,afade=t=out:st={fade_out:.2f}:d=0.15,aresample=44100"
    cmd = ["ffmpeg", "-v", "error", "-y", "-user_agent", USER_AGENT,
           "-ss", str(clip["start"]), "-i", clip["derivativeURL"], "-t", str(clip["duration"]),
           "-vf", vf, "-af", af, "-ac", "2",
           "-c:v", "libx264", "-profile:v", "high", "-crf", "26", "-preset", "slow",
           "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", str(dest)]
    for attempt in range(5):  # Commons answers bursts with 429s, so wait and retry
        if subprocess.run(cmd).returncode == 0:
            return
        time.sleep(60)
    sys.exit(f"could not cut {clip['id']}")

def main():
    source = json.loads((ROOT / "content/real.source.json").read_text())["clips"]
    words = json.loads((ROOT / "content/words.source.json").read_text())
    known = {w["id"] for w in words}
    bundle = json.loads((OUT / "clips.json").read_text())

    real = []
    for clip in source:
        tokens = []
        for text, word, role, start, end, *meaning in clip["tokens"]:
            if word and word not in known:
                sys.exit(f"{clip['id']}: {word} is missing from words.source.json")
            token = {"text": text, "start": start, "end": end}
            if word: token["word"] = word
            if role: token["role"] = role
            if meaning: token["meaningHere"] = meaning[0]
            tokens.append(token)
        real.append({"id": clip["id"], "topic": clip["topic"], "english": clip["en"],
                     "newWord": clip["target"], "duration": clip["duration"],
                     "video": f"{clip['id']}.mp4", "glyph": clip["glyph"],
                     "voice": f"{clip['speaker']}, {clip['author']}, {clip['licence']} (Wikimedia Commons)",
                     "realPerson": True,
                     "tokens": tokens})
        if "--video" in sys.argv:
            render(clip, OUT / "Clips" / f"{clip['id']}.mp4")
            time.sleep(3)
        print(clip["id"], clip["duration"], "".join(t["text"] for t in tokens))

    bundle["clips"] = [c for c in bundle["clips"] if not c["id"].startswith("real-")] + real
    (OUT / "clips.json").write_text(json.dumps(bundle, ensure_ascii=False, indent=1))
    (OUT / "words.json").write_text(json.dumps(words, ensure_ascii=False, indent=1))

main()
