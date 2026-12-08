#!/usr/bin/env python3
"""Speaks every sentence in content/clips.source.json with an ElevenLabs Japanese voice.

Writes <id>.caf and <id>.marks.json per clip into <out-dir>, the same files scripts/content/tts.swift
writes, so build_clips.py turns them into clips unchanged.

The voice is sent the sentence in kana (each {漢字|かな} replaced by its reading), because ElevenLabs
guesses kanji readings and gets some wrong (店 as め, 終電 as ちゅうてん). Its character timestamps
then give the time each token's first kana is spoken, written as one mark per token at the token's
place in the kanji sentence the subtitles show.

Usage: ELEVENLABS_API_KEY=... python3 scripts/content/tts_elevenlabs.py <out-dir>
Then:  python3 scripts/content/build_clips.py <out-dir> && python3 scripts/content/build_real.py
The key stays in the environment; nothing here writes it anywhere.
"""
import base64, json, os, re, subprocess, sys, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MODEL = "eleven_multilingual_v2"
SAMPLE_RATE = 44100
# One voice per topic, from ElevenLabs' shared library, so the feed doesn't sound like one person.
VOICES = {
    "food": ("PmgfHCGeS5b7sH90BOOJ", "Fumi"),
    "tokyo": ("Mv8AjrYZCBkdsmDHNwcB", "Ishibashi"),
    "anime": ("OSwaPSNdfituxkWcjlkR", "Kano"),
}

def plain(markup):
    return re.sub(r"\{([^|}]+)\|[^}]+\}", r"\1", markup)

def reading(markup):
    return re.sub(r"\{[^|}]+\|([^}]+)\}", r"\1", markup)

def speak(text, voice_id, key):
    body = json.dumps({"text": text, "model_id": MODEL,
                       "voice_settings": {"stability": 0.55, "similarity_boost": 0.8, "speed": 0.92}}).encode()
    request = urllib.request.Request(
        f"https://api.elevenlabs.io/v1/text-to-speech/{voice_id}/with-timestamps?output_format=mp3_44100_128",
        data=body, headers={"xi-api-key": key, "Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)

def main():
    key = os.environ["ELEVENLABS_API_KEY"]
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    source = json.loads((ROOT / "content/clips.source.json").read_text())
    for clip in source["clips"]:
        text = "".join(plain(t[0]) for t in clip["tokens"])
        spoken = "".join(reading(t[0]) for t in clip["tokens"])
        voice_id, voice_name = VOICES[clip["topic"]]
        result = speak(spoken, voice_id, key)
        mp3 = out / f"{clip['id']}.mp3"
        mp3.write_bytes(base64.b64decode(result["audio_base64"]))
        caf = out / f"{clip['id']}.caf"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(mp3), "-ac", "1", "-ar", str(SAMPLE_RATE),
                        "-c:a", "pcm_f32le", str(caf)], check=True)
        samples = int(float(subprocess.run(
            ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(caf)],
            capture_output=True, text=True, check=True).stdout) * SAMPLE_RATE)
        # One mark per token, in the shape tts.swift writes: UTF-16 location in the kanji sentence and
        # the byte offset of a float32 sample (build_clips divides by 4).
        alignment = result["alignment"]
        if "".join(alignment["characters"]) != spoken:
            sys.exit(f"{clip['id']}: ElevenLabs aligned different text than it was sent")
        starts = alignment["character_start_times_seconds"]
        marks, location, kana = [], 0, 0
        for token in clip["tokens"]:
            marks.append({"location": location, "length": 1, "sample": int(starts[kana] * SAMPLE_RATE * 4)})
            location += len(plain(token[0]).encode("utf-16-le")) // 2
            kana += len(reading(token[0]))
        (out / f"{clip['id']}.marks.json").write_text(json.dumps({
            "sampleRate": SAMPLE_RATE, "samples": samples, "voice": voice_name,
            "credit": f"{voice_name} (ElevenLabs)", "marks": marks}))
        print(clip["id"], voice_name, round(samples / SAMPLE_RATE, 2), spoken)

main()
