#!/usr/bin/env python3
"""Builds the app's clip bundle from the hand-written source content.

Inputs:  content/clips.source.json, content/words.source.json, and a folder of TTS output
         (<id>.caf + <id>.marks.json from scripts/content/tts_elevenlabs.py, or from
         scripts/content/tts.swift on a Mac for Apple's voice).
Outputs: LangBang/Resources/Content/clips.json, words.json and Clips/<id>.mp4.

Word timings come from the synthesizer's word markers. Tokens that share one marker
(the voice often groups a particle with the next word) split that span by kana length.
Usage: python3 scripts/content/build_clips.py <tts-dir> [--no-video]
"""
import json, re, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "LangBang/Resources/Content"
LEAD_IN = 0.45      # silence before the voice starts, seconds
TAIL = 0.9          # silence after it ends
FONT = "/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf"

PALETTES = {  # (dark, mid, hot) per topic
    "food":  ("0x1a0602", "0x8a1c05", "0xff5a1f"),
    "tokyo": ("0x05051a", "0x2a1bd6", "0xff2e88"),
    "anime": ("0x0c0420", "0x5b1fe0", "0x00d9a3"),
}
GLYPHS = {"food-1": "麺", "food-2": "朝", "food-3": "寿", "food-4": "腹", "food-5": "母",
          "tokyo-1": "電", "tokyo-2": "駅", "tokyo-3": "終", "tokyo-4": "買", "tokyo-5": "夜",
          "anime-1": "難", "anime-2": "覚", "anime-3": "倒", "anime-4": "見", "anime-5": "勝"}

def plain(markup):
    return re.sub(r"\{([^|}]+)\|[^}]+\}", r"\1", markup)

def kana_len(markup):
    return len(re.sub(r"\{[^|}]+\|([^}]+)\}", r"\1", markup))

def timings(tokens, marks, duration):
    """Start/end seconds per token, from marker char offsets."""
    starts, pos = [], 0
    for t in tokens:
        starts.append(pos)
        pos += len(plain(t[0]).encode("utf-16-le")) // 2
    sr = marks["sampleRate"]
    # time at which each char offset begins speaking (bytes -> float32 samples -> seconds)
    points = sorted({(m["location"], m["sample"] / 4 / sr) for m in marks["marks"]})
    def marker_time(char):
        best = 0.0
        for loc, t in points:
            if loc <= char:
                best = t
        return best
    raw = [marker_time(s) for s in starts]
    # spread tokens that share a marker time across the gap to the next distinct time
    out = list(raw)
    i = 0
    while i < len(tokens):
        j = i
        while j + 1 < len(tokens) and raw[j + 1] == raw[i]:
            j += 1
        nxt = raw[j + 1] if j + 1 < len(tokens) else duration
        weights = [max(kana_len(tokens[k][0]), 1) if tokens[k][1] else 0.3 for k in range(i, j + 1)]
        total, acc = sum(weights), 0.0
        for k in range(i, j + 1):
            out[k] = raw[i] + (nxt - raw[i]) * acc / total
            acc += weights[k - i]
        i = j + 1
    ends = out[1:] + [duration]
    return [(round(s + LEAD_IN, 3), round(e + LEAD_IN, 3)) for s, e in zip(out, ends)]

def render(clip, tts, dest, length):
    dark, mid, hot = PALETTES[clip["topic"]]
    glyph = GLYPHS[clip["id"]]
    seed = sum(map(ord, clip["id"])) % 997
    vf = (
        f"gradients=s=720x1280:r=30:c0={dark}:c1={mid}:c2={hot}:c3={dark}:n=4:speed=0.012:seed={seed}:d={length},"
        f"drawtext=fontfile={FONT}:text='{glyph}':fontsize=1250:fontcolor=white@0.10:x=-180+t*14:y=60,"
        f"drawtext=fontfile={FONT}:text='{glyph}':fontsize=1250:fontcolor=black@0.25:x=-168+t*14:y=72,"
        "noise=alls=22:allf=u,vignette=PI/4,format=yuv420p"
    )
    af = f"adelay={int(LEAD_IN*1000)},apad=whole_dur={length}"
    subprocess.run([
        "ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", vf.split(",", 1)[0],
        "-i", str(tts / f"{clip['id']}.caf"),
        "-filter_complex", f"[0:v]{vf.split(',', 1)[1]}[v];[1:a]{af},aresample=44100[a]",
        "-map", "[v]", "-map", "[a]", "-t", f"{length}",
        "-c:v", "libx264", "-profile:v", "high", "-crf", "26", "-preset", "slow", "-pix_fmt", "yuv420p",
        "-c:a", "aac", "-b:a", "96k", "-movflags", "+faststart", str(dest),
    ], check=True)

def main():
    tts = Path(sys.argv[1])
    video = "--no-video" not in sys.argv
    source = json.loads((ROOT / "content/clips.source.json").read_text())
    words = json.loads((ROOT / "content/words.source.json").read_text())
    (OUT / "Clips").mkdir(parents=True, exist_ok=True)
    clips = []
    for clip in source["clips"]:
        marks = json.loads((tts / f"{clip['id']}.marks.json").read_text())
        spoken = marks["samples"] / marks["sampleRate"]
        times = timings(clip["tokens"], marks, spoken)
        length = round(spoken + LEAD_IN + TAIL, 2)
        tokens = []
        for t, (start, end) in zip(clip["tokens"], times):
            token = {"text": t[0], "start": start, "end": end}
            if t[1]: token["word"] = t[1]
            if t[2]: token["role"] = t[2]
            if len(t) > 3: token["meaningHere"] = t[3]
            tokens.append(token)
        clips.append({"id": clip["id"], "topic": clip["topic"], "english": clip["en"],
                      "newWord": clip["target"], "duration": length, "video": f"{clip['id']}.mp4",
                      "glyph": GLYPHS[clip["id"]], "voice": marks.get("credit", f"{marks['voice']} (Apple text-to-speech)"),
                      "tokens": tokens})
        if video:
            render(clip, tts, OUT / "Clips" / f"{clip['id']}.mp4", length)
        print(clip["id"], length, [(plain(t[0]), s) for t, (s, _) in zip(clip["tokens"], times)])
    (OUT / "clips.json").write_text(json.dumps({"topics": source["topics"], "clips": clips}, ensure_ascii=False, indent=1))
    (OUT / "words.json").write_text(json.dumps(words, ensure_ascii=False, indent=1))

main()
