#!/usr/bin/env python3
"""Speaks every card and dictionary word with an ElevenLabs voice, once, into the app bundle.

The new-word card and the dictionary say a word and then its meaning. This writes one small audio
file for each thing they can say: every word's dictionary form, every form a clip uses it in, and
every short English meaning. The app plays the files; it never calls ElevenLabs and holds no key.

Japanese is sent in kana (each {漢字|かな} replaced by its reading), because the voice guesses kanji
readings and gets some wrong. Files already on disk are kept, so a second run only fills gaps.

Writes LangBang/Resources/Voice/voice-ja-NNN.m4a and voice-en-NNN.m4a, and
LangBang/Resources/Content/voice.json, which maps what is said to its file.

Usage: ELEVENLABS_API_KEY=... python3 scripts/content/voice_words.py
The key stays in the environment; nothing here writes it anywhere.
"""
import json, os, re, subprocess, sys, urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONTENT = ROOT / "LangBang/Resources/Content"
OUT = ROOT / "LangBang/Resources/Voice"
MODEL = "eleven_multilingual_v2"
# The agent the Talk tab calls. Its voice says the words, so the cards and the call sound like one Bang.
AGENT = "agent_7601m9bgd43kfrbb7g9xg21am35q"
# Used when the key may not read the agent: the feed's food voice, from ElevenLabs' shared library.
FALLBACK_VOICE = ("PmgfHCGeS5b7sH90BOOJ", "Fumi")

def reading(markup):
    return re.sub(r"\{[^|}]+\|([^}]+)\}", r"\1", markup)

def short_meaning(word):
    """The same cut the app makes in `Word.shortMeaning`."""
    if word.get("gloss"):
        return word["gloss"]
    first = (word.get("meanings") or [""])[0]
    return first.split("(")[0].split(",")[0].strip()

def call(url, key, body=None):
    request = urllib.request.Request(url, data=None if body is None else json.dumps(body).encode(),
                                     headers={"xi-api-key": key, "Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()

def agent_voice(key):
    try:
        agent = json.loads(call(f"https://api.elevenlabs.io/v1/convai/agents/{AGENT}", key))
        voice_id = agent["conversation_config"]["tts"]["voice_id"]
        name = json.loads(call(f"https://api.elevenlabs.io/v1/voices/{voice_id}", key)).get("name", voice_id)
        # The library lists a voice as "Fumi - Inviting, Balanced and Soft"; the credit wants the name.
        return voice_id, name.split(" - ")[0]
    except (urllib.error.URLError, KeyError, ValueError) as error:
        print(f"Could not read the agent's voice ({error}); using {FALLBACK_VOICE[1]}.")
        return FALLBACK_VOICE

def speak(text, language, voice_id, key, target):
    """One line to an .m4a. A single word needs the language named, or a short kana word is read as English."""
    body = {"text": text, "model_id": MODEL, "language_code": language,
            "voice_settings": {"stability": 0.6, "similarity_boost": 0.8, "speed": 0.9}}
    mp3 = call(f"https://api.elevenlabs.io/v1/text-to-speech/{voice_id}?output_format=mp3_44100_128", key, body)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", "pipe:0", "-ac", "1", "-ar", "44100",
                    "-c:a", "aac", "-b:a", "64k", str(target)], input=mp3, check=True)

def main():
    key = os.environ["ELEVENLABS_API_KEY"]
    words = json.loads((CONTENT / "words.json").read_text())
    words = words["words"] if isinstance(words, dict) else words
    clips = json.loads((CONTENT / "clips.json").read_text())["clips"]
    japanese = {reading(word["lemma"]) for word in words}
    english = {short_meaning(word) for word in words}
    for clip in clips:
        for token in clip["tokens"]:
            if token.get("word"):
                japanese.add(reading(token["text"]))
                if token.get("gloss"):
                    english.add(token["gloss"])
    english = {line for line in english if line and not line.startswith("(")}

    manifest_path = CONTENT / "voice.json"
    manifest = json.loads(manifest_path.read_text()) if manifest_path.exists() else {"ja": {}, "en": {}}
    voice_id, voice_name = agent_voice(key)
    OUT.mkdir(parents=True, exist_ok=True)
    jobs = []
    for language, lines in (("ja", japanese), ("en", english)):
        table = manifest[language]
        for line in sorted(lines):
            if line not in table:
                table[line] = f"voice-{language}-{len(table) + 1:03d}"
            target = OUT / f"{table[line]}.m4a"
            if not target.exists():
                jobs.append((line, language, target))
    print(f"{len(japanese)} Japanese and {len(english)} English lines; {len(jobs)} to speak as {voice_name}.")

    def run(job):
        line, language, target = job
        try:
            speak(line, language, voice_id, key, target)
            return None
        except (urllib.error.URLError, subprocess.CalledProcessError) as error:
            return f"{line}: {error}"
    with ThreadPoolExecutor(max_workers=4) as pool:
        failed = [error for error in pool.map(run, jobs) if error]

    manifest["voice"] = voice_name
    manifest["credit"] = f"{voice_name} (ElevenLabs)"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=1, sort_keys=True) + "\n")
    if failed:
        sys.exit("Not spoken:\n" + "\n".join(failed))
    print(f"Wrote {manifest_path.relative_to(ROOT)} and {len(jobs)} files in {OUT.relative_to(ROOT)}.")

if __name__ == "__main__":
    main()
