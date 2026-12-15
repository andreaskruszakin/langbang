#!/usr/bin/env python3
"""Plays study rounds on the real bundle, following "How the study flow works" in
Docs/langbang/exercise-v1/PLAN.md and the opening rule in content.md, to prove the content is
enough for the flow and tells its story: meet a word, keep running into it, then prove it.
Usage: python3 scripts/content/check_rounds.py [--verbose]. Exits 1 when a check fails.

Checks three rounds each for placements 0, 1 and 2 (the default):
- every round is full (1 opening clip, 10 clips with no unknown word, 5 tests), no clip twice
- after the です introduction, alternate five examples with five reviews when available
- result 0, round 2 brings です back in 美味しいです and tests it
- result 1, round 1: the opening clip has at most 5 word tokens, every clip after it at most 8
- round 1 of the default holds at least 2 landscape clips
And placement result 3 gives at least one full round.

The simulated learner answers every test right and stays for every clip, so no clip comes back
for being skipped and no word is "wrong last round". The engine in the app is the real thing; this
is a model of the same rules, kept small enough to read beside the plan.
"""
import json, statistics, sys
from itertools import zip_longest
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
        self.level = {w: TOP for w, e in words.items() if e["band"] <= max(1, result) or e["pos"] in GRAMMAR}
        if result == 0:
            del self.level["desu"]
        self.watched = set()
        self.introduced = {}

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

def alternate(a, b):
    return [clip for pair in zip_longest(a, b) for clip in pair if clip]

def starter():
    intros = [c for c in clips if c.get("newWord") == "desu" and "desu" in clip_words(c)]
    intros.sort(key=lambda c: int(c["id"].split("-")[-1]))
    names = [c for c in intros if all(w == "desu" or words[w]["pos"] == "proper noun" for w in clip_words(c))]
    return alternate(names, [c for c in intros if c not in names])[:11]

def matches(token, word):
    return token.get("word") == word and (word != "desu" or token["text"] == words[word]["lemma"])

def bridge(pool, new_words, review):
    for word in review:
        pairs = []
        for c in pool:
            old = next((t for t in c["tokens"] if matches(t, word)), None)
            new = next((t for t in c["tokens"] if t.get("word") in new_words), None)
            if old and new:
                pairs.append((bool(old.get("form") or new.get("form")), size(c), c))
        if pairs:
            return min(pairs, key=lambda pair: pair[:2])[2]["id"], word
    return None, None

def plain_clips(learner, new_words, review):
    """These rounds must have ten unwatched choices. A shortage fails the check."""
    pool = [c for c in clips if c["id"] not in learner.watched and not learner.unknown(c)]
    examples = [c for c in pool if set(new_words).intersection(clip_words(c))]
    reviews = [c for c in pool if c not in examples]
    pair, _ = bridge(examples, new_words, review)
    examples.sort(key=lambda c: c["id"] != pair)
    def key(c):
        rank = next((i for i, w in enumerate(review) if any(matches(t, w) for t in c["tokens"])), len(review))
        vocabulary = any(words[w]["pos"] not in GRAMMAR + ("proper noun",) for w in clip_words(c))
        return rank, min(learner.learning(c), default=TOP), not vocabulary, size(c)
    return alternate(examples, sorted(reviews, key=key))[:10]

def tests(learner, new_words, round_clips, review):
    """Only an explicitly taught です can appear as a grammar question."""
    priority = new_words + review
    places = {}
    for c in round_clips:
        for w in clip_words(c):
            if words[w]["pos"] in GRAMMAR + ("proper noun",):
                if w != "desu" or w not in priority or not any(matches(t, w) for t in c["tokens"]):
                    continue
            places.setdefault(w, []).append(c["id"])
    pair, returning = bridge(round_clips, new_words, review)
    by_level = sorted(places, key=learner.level.get)
    picked, used = [], set()
    for ids, reuse in [(priority, True), (by_level, False), (by_level, True)]:
        for w in ids:
            if w in picked or w not in places:
                continue
            unused = [c for c in places[w] if c not in used]
            if unused or reuse:
                used.add(min(unused or places[w], key=lambda c: (c != pair) if w == returning else (c == pair)))
                picked.append(w)
                if len(picked) == 5:
                    return picked
    return picked

def distractors(word_id):
    """Three meanings of other words, same part of speech first, never one matching the answer."""
    right = meaning(word_id)
    pos = words[word_id]["pos"]
    others = [w for w in words if w != word_id and meaning(w) != right]
    same = [w for w in others if words[w]["pos"] == pos]
    picks = list(dict.fromkeys(meaning(w) for w in same + others))
    return picks[:3]

def play_round(learner):
    intro = starter() if "desu" not in learner.level else []
    opener = intro[0] if intro else opening_clip(learner)
    new_words = learner.unknown(opener) if opener else []
    review = sorted(learner.introduced, key=learner.introduced.get)
    for w in new_words:
        learner.level[w] = 1
        learner.introduced[w] = 0
    played = [opener] if opener else []
    if opener:
        learner.watched.add(opener["id"])
    plain = intro[1:] if intro else plain_clips(learner, new_words, review)
    played += plain
    for c in played:
        learner.watched.add(c["id"])
        for w in clip_words(c):
            if w in learner.introduced:
                learner.introduced[w] = len(learner.watched)
    asked = tests(learner, new_words, played, review)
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
    learner, out = Learner(result), []
    for n in range(1, rounds + 1):
        before = learner.watched.copy()
        r = play_round(learner)
        out.append(r)
        print(describe(n, r))
        if not full(r):
            problems.append(f"result {result}: round {n} is not full")
            continue
        ids = [r["opener"]["id"]] + [c["id"] for c in r["plain"]]
        if before & set(ids) or len(set(ids)) != len(ids):
            problems.append(f"result {result}: round {n} plays a clip twice")
        if len(set(r["tests"])) != 5 or any(learner.unknown(c) for c in r["plain"]):
            problems.append(f"result {result}: round {n} repeats a question or adds an unknown word")
    return out

def story(result, rounds):
    for n, r in enumerate(rounds, 1):
        if not full(r):
            continue
        new = r["new"][0] if len(r["new"]) == 1 else None
        if result == 0 and n == 1:
            if new != "desu" or r["holding"] != 10:
                problems.append("result 0: the first round must say です eleven times")
            continue
        if result == 0 and n == 2:
            if clip_words(r["plain"][0]) != ["oishii", "desu"] or r["tests"][:2] != ["oishii", "desu"]:
                problems.append("result 0: round 2 must bring back です in 美味しいです and test both words")
        if not new or not is_content(new):
            problems.append(f"result {result}: round {n}'s new word {r['new']} is not one content word")
        if r["holding"] < COMES_BACK:
            problems.append(f"result {result}: round {n}'s new word is in {r['holding']} clips after the opener, under {COMES_BACK}")
        expected = 4 if result == 1 and n == 3 else 5
        positions = [i for i, c in enumerate(r["plain"]) if new in clip_words(c)]
        if positions != list(range(0, 2 * expected, 2)):
            problems.append(f"result {result}: round {n} needs {expected} alternating examples, got {positions}")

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

print("placement result 0, three rounds:")
story(0, run(0, 3))

print("placement result 3, one round:")
run(3, 1)

for p in problems:
    print("FAIL", p)
print("check_rounds: " + ("passed" if not problems else f"{len(problems)} problems"))
sys.exit(1 if problems else 0)
