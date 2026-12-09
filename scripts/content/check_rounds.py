#!/usr/bin/env python3
"""Plays study rounds on the real bundle, following "How the study flow works" in
Docs/langbang/exercise-v1/PLAN.md and the opening rule in content.md, to prove the content is
enough for the flow and tells its story: meet a word, keep running into it, then prove it.
Usage: python3 scripts/content/check_rounds.py [--verbose]. Exits 1 when a check fails.

Checks, for placement result 2 (the default) and result 1 (the beginner), three rounds each:
- every round is full (1 opening clip, 10 clips with no unknown word, 5 tests), no clip twice
- the round's new word is a content word (noun, verb or adjective), said in the opening clip
  and in at least 4 of the ten clips after it
- result 1, round 1: the opening clip has at most 5 word tokens, every clip after it at most 8
- round 1 of the default holds at least 2 landscape clips
And placement result 3 gives at least one full round.

The simulated learner answers every test right and stays for every clip, so no clip comes back
for being skipped and no word is "wrong last round". The engine in the app is the real thing; this
is a model of the same rules, kept small enough to read beside the plan.
"""
import json, statistics, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "LangBang/Resources/Content"
TOP = 4
GRAMMAR = ("particle", "copula", "auxiliary")
COMES_BACK = 4          # an opening word must come back in at least this many clips
FIRST_OPENER_MAX = 5    # word tokens in result 1's first opening clip
FIRST_FOLLOWER_MAX = 8  # word tokens in each clip after it
VERBOSE = "--verbose" in sys.argv

clips = json.loads((OUT / "clips.json").read_text())["clips"]
words = {w["id"]: w for w in json.loads((OUT / "words.json").read_text())}
study = json.loads((OUT / "study.json").read_text())["placement"]
order = {c["id"]: i for i, c in enumerate(clips)}

def clip_words(clip):
    return list(dict.fromkeys(t["word"] for t in clip["tokens"] if t.get("word")))

def size(clip):
    """Word tokens in a clip: every token tied to a word, punctuation left out."""
    return sum(1 for t in clip["tokens"] if t.get("word"))

def is_content(word_id):
    """A noun, verb or adjective a learner would want as a new word. Names, pronouns, adverbs,
    fillers and grammar words are not."""
    pos = words[word_id]["pos"]
    if pos.startswith(("pronoun", "proper noun")):
        return False
    return pos.startswith(("noun", "verb", "i-adjective", "na-adjective"))

def meaning(word_id):
    w = words[word_id]
    return (w.get("gloss") or w["meanings"][0]).lower()

class Learner:
    """Word levels (no record means unknown, 1 to 3 learning, 4 known) and watched clips."""
    def __init__(self, result):
        self.level = {w: TOP for w, e in words.items() if e["band"] <= result or e["pos"] in GRAMMAR}
        self.watched = set()

    def unknown(self, clip):
        return [w for w in clip_words(clip) if w not in self.level]

    def learning(self, clip):
        return [self.level[w] for w in clip_words(clip) if self.level.get(w, TOP) < TOP]

def comes_back(learner, word_id, opener):
    """Unwatched clips, other than the opener, whose only unknown word is this one: the clips
    that open up the moment the word is learned."""
    return sum(1 for c in clips if c["id"] != opener["id"] and c["id"] not in learner.watched
               and learner.unknown(c) == [word_id])

def opening_clip(learner):
    """The rule in content.md. Among unwatched clips with exactly one unknown word, and that word
    a content word, open on the one whose word comes back in the most clips (at least 4); ties go
    to the commoner word (lower band), then the shorter clip, then clip order. With no such clip,
    fall back to the plan's first rule: one unknown word, commonest first, then clip order; else
    the fewest unknown words."""
    fresh = [c for c in clips if c["id"] not in learner.watched and learner.unknown(c)]
    ones = [c for c in fresh if len(learner.unknown(c)) == 1]
    story = [(comes_back(learner, learner.unknown(c)[0], c), c) for c in ones if is_content(learner.unknown(c)[0])]
    story = [(n, c) for n, c in story if n >= COMES_BACK]
    if story:
        return min(story, key=lambda nc: (-nc[0], words[learner.unknown(nc[1])[0]]["band"],
                                          size(nc[1]), order[nc[1]["id"]]))[1]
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
    holding = sum(1 for c in plain if any(w in new_words for w in clip_words(c)))
    return {"opener": opener, "new": new_words, "plain": plain, "tests": asked, "holding": holding,
            "median": statistics.median(size(c) for c in played) if played else 0}

def full(r):
    return bool(r and r["opener"] and len(r["plain"]) == 10 and len(r["tests"]) == 5)

def shape(c):
    return "L" if c["width"] > c["height"] else "P"

def describe(n, r):
    if not r:
        return f"  round {n}: no round (a test had fewer than three wrong answers)"
    opener = f"{r['opener']['id']}{shape(r['opener'])} ({size(r['opener'])} words)" if r["opener"] else "none"
    line = (f"  round {n}: new {','.join(r['new']) or 'none'}; opening {opener}; "
            f"{r['holding']} of {len(r['plain'])} clips after it hold the new word; "
            f"median {r['median']:g} words; tests {', '.join(r['tests'])}")
    if VERBOSE:
        line += "\n    clips: " + " ".join(f"{c['id']}{shape(c)}({size(c)})" for c in r["plain"])
    return line

problems = []
def run(result, rounds):
    learner, used, out = Learner(result), set(), []
    for n in range(1, rounds + 1):
        before = set(used)
        r = play_round(learner, used)
        out.append(r)
        print(describe(n, r))
        if not full(r):
            problems.append(f"result {result}: round {n} is not full")
            continue
        ids = [r["opener"]["id"]] + [c["id"] for c in r["plain"]]
        if before & set(ids) or len(set(ids)) != len(ids):
            problems.append(f"result {result}: round {n} plays a clip twice")
    return out

def story(result, rounds):
    for n, r in enumerate(rounds, 1):
        if not full(r):
            continue
        new = r["new"][0] if len(r["new"]) == 1 else None
        if not new or not is_content(new):
            problems.append(f"result {result}: round {n}'s new word {r['new']} is not one content word")
        if r["holding"] < COMES_BACK:
            problems.append(f"result {result}: round {n}'s new word is in {r['holding']} clips after the opener, under {COMES_BACK}")

default = study["defaultResult"]
print(f"{len(clips)} clips, {sum(c['width'] > c['height'] for c in clips)} landscape")
print(f"placement result {default} (the default), three rounds:")
rounds = run(default, 3)
story(default, rounds)
if full(rounds[0]):
    first = [rounds[0]["opener"]] + rounds[0]["plain"]
    landscape = sum(c["width"] > c["height"] for c in first)
    print(f"  round 1 holds {landscape} landscape clips")
    if landscape < 2:
        problems.append("round 1 holds fewer than 2 landscape clips")

print("placement result 1 (the beginner), three rounds:")
rounds = run(1, 3)
story(1, rounds)
if full(rounds[0]):
    r = rounds[0]
    longest = max(size(c) for c in r["plain"])
    print(f"  round 1: opening clip {size(r['opener'])} words, longest clip after it {longest} words")
    if size(r["opener"]) > FIRST_OPENER_MAX:
        problems.append(f"result 1: round 1 opens on {size(r['opener'])} words, over {FIRST_OPENER_MAX}")
    if longest > FIRST_FOLLOWER_MAX:
        problems.append(f"result 1: round 1 has a clip of {longest} words, over {FIRST_FOLLOWER_MAX}")

print("placement result 3, one round:")
run(3, 1)

for p in problems:
    print("FAIL", p)
print("check_rounds: " + ("passed" if not problems else f"{len(problems)} problems"))
sys.exit(1 if problems else 0)
