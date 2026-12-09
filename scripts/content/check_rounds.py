#!/usr/bin/env python3
"""Plays study rounds on the real bundle, following "How the study flow works" in
Docs/langbang/exercise-v1/PLAN.md rule for rule, to prove the content is enough for the flow.
Usage: python3 scripts/content/check_rounds.py [--verbose]. Exits 1 when a check fails.

Checks:
- from the default placement result, three rounds run in full (1 opening clip, 10 clips with no
  unknown word, 5 tests) with no clip used twice across them
- round one holds at least 2 landscape clips
- placement results 1 and 3 each give at least one full round

The simulated learner answers every test right and stays for every clip, so no clip comes back
for being skipped and no word is "wrong last round". The engine in the app is the real thing; this
is a model of the same rules, kept small enough to read beside the plan.
"""
import json, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "LangBang/Resources/Content"
TOP = 4
GRAMMAR = ("particle", "copula", "auxiliary")
VERBOSE = "--verbose" in sys.argv

clips = json.loads((OUT / "clips.json").read_text())["clips"]
words = {w["id"]: w for w in json.loads((OUT / "words.json").read_text())}
study = json.loads((OUT / "study.json").read_text())["placement"]
order = {c["id"]: i for i, c in enumerate(clips)}

def clip_words(clip):
    return list(dict.fromkeys(t["word"] for t in clip["tokens"] if t.get("word")))

def meaning(word_id):
    w = words[word_id]
    return (w.get("gloss") or w["meanings"][0]).lower()

class Learner:
    """Word levels (no record means unknown, 1 to 3 learning, 4 known) and watched clips."""
    def __init__(self, result):
        self.level = {w: TOP for w, e in words.items() if e["band"] <= result or e["pos"] in GRAMMAR}
        self.watched = set()
        self.collected = 0

    def unknown(self, clip):
        return [w for w in clip_words(clip) if w not in self.level]

    def learning(self, clip):
        return [self.level[w] for w in clip_words(clip) if self.level.get(w, TOP) < TOP]

def opening_clip(learner):
    """The unwatched clip with exactly one unknown word, commonest unknown first, then clip order.
    Else the unwatched clip with the fewest unknown words. None when no clip has any."""
    fresh = [c for c in clips if c["id"] not in learner.watched and learner.unknown(c)]
    ones = [c for c in fresh if len(learner.unknown(c)) == 1]
    if ones:
        return min(ones, key=lambda c: (words[learner.unknown(c)[0]]["band"], order[c["id"]]))
    if fresh:
        return min(fresh, key=lambda c: (len(learner.unknown(c)), order[c["id"]]))
    return None

def plain_clips(learner, new_words, used):
    """Up to ten clips with no unknown word, in the plan's order: holds the round's new word,
    holds other learning words (lowest level first), never watched before watched, clip order."""
    pool = [c for c in clips if c["id"] not in used and not learner.unknown(c)]
    def key(c):
        holds_new = any(w in new_words for w in clip_words(c))
        learning = learner.learning(c)
        return (0 if holds_new else 1, min(learning) if learning else TOP,
                1 if c["id"] in learner.watched else 0, order[c["id"]])
    return sorted(pool, key=key)[:10]

def tests(learner, new_words, round_clips):
    """Five words from clips that counted this round, in the plan's order, never one twice.
    Grammar words (particles, the copula, auxiliaries) are left out of tests."""
    in_round = list(dict.fromkeys(w for c in round_clips for w in clip_words(c)))
    testable = [w for w in in_round if words[w]["pos"] not in GRAMMAR]
    picked = [w for w in new_words if w in testable]
    learning = sorted((w for w in testable if learner.level.get(w, TOP) < TOP and w not in picked),
                      key=lambda w: (learner.level[w], in_round.index(w)))
    picked += learning
    picked += [w for w in testable if learner.level.get(w) == TOP and w not in picked]
    return picked[:5]

def distractors(word_id):
    """Three meanings of other words, same part of speech first, never one matching the answer."""
    right = meaning(word_id)
    pos = words[word_id]["pos"]
    others = [w for w in words if w != word_id and meaning(w) != right]
    same = [w for w in others if words[w]["pos"] == pos]
    picks = list(dict.fromkeys(meaning(w) for w in same + others))
    return picks[:3]

def play_round(learner, used):
    opener = opening_clip(learner)
    new_words = learner.unknown(opener) if opener else []
    for w in new_words:
        learner.collected += 1
        learner.level[w] = 1
    played = [opener] if opener else []
    if opener:
        learner.watched.add(opener["id"])
        used.add(opener["id"])
    plain = plain_clips(learner, new_words, used)
    for c in plain:
        learner.watched.add(c["id"])
        used.add(c["id"])
    played += plain
    asked = tests(learner, new_words, played)
    for w in asked:
        if len(distractors(w)) < 3:
            return None
        learner.level[w] = min(TOP, learner.level.get(w, TOP) + 1)
    return {"opener": opener, "new": new_words, "plain": plain, "tests": asked}

def full(r):
    return bool(r and r["opener"] and len(r["plain"]) == 10 and len(r["tests"]) == 5)

def describe(n, r):
    if not r:
        return f"  round {n}: no round (a test had fewer than three wrong answers)"
    shape = lambda c: "L" if c["width"] > c["height"] else "P"
    opener = f"{r['opener']['id']}{shape(r['opener'])} new {','.join(r['new'])}" if r["opener"] else "none"
    line = (f"  round {n}: opening {opener}; {len(r['plain'])} clips with no unknown word; "
            f"{len(r['tests'])} tests ({', '.join(r['tests'])})")
    if VERBOSE:
        line += "\n    clips: " + " ".join(c["id"] + shape(c) for c in r["plain"])
    return line

problems = []
def run(result, rounds):
    learner, used, out = Learner(result), set(), []
    for _ in range(rounds):
        before = set(used)
        r = play_round(learner, used)
        if r:
            ids = ([r["opener"]["id"]] if r["opener"] else []) + [c["id"] for c in r["plain"]]
            if before & set(ids):
                problems.append(f"result {result}: a clip came back in a later round")
        out.append(r)
    return out

default = study["defaultResult"]
print(f"{len(clips)} clips, {sum(c['width'] > c['height'] for c in clips)} landscape")
print(f"placement result {default} (the default), three rounds:")
rounds = run(default, 3)
for n, r in enumerate(rounds, 1):
    print(describe(n, r))
    if not full(r):
        problems.append(f"result {default}: round {n} is not full")
if rounds and rounds[0]:
    first = ([rounds[0]["opener"]] if rounds[0]["opener"] else []) + rounds[0]["plain"]
    landscape = sum(c["width"] > c["height"] for c in first)
    print(f"  round 1 holds {landscape} landscape clips")
    if landscape < 2:
        problems.append("round 1 holds fewer than 2 landscape clips")
for result in (1, 3):
    print(f"placement result {result}, one round:")
    r = run(result, 1)[0]
    print(describe(1, r))
    if not full(r):
        problems.append(f"result {result}: round 1 is not full")

for p in problems:
    print("FAIL", p)
print("check_rounds: " + ("passed" if not problems else f"{len(problems)} problems"))
sys.exit(1 if problems else 0)
