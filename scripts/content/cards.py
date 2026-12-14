"""What a word card shows besides the word: its kind (`cardKind`) and its own drawing (`art`).
build_real.py calls apply() on every build, so the keys survive a rebuild; check_content.py imports
the same lists to check them. Docs/langbang/exercise-v1/CARDS.md has the card these keys feed.

The kind comes from `pos` where `pos` settles it: verbs are doing; adjectives, adverbs, pre-nouns
(この, どんな) and conjunctions (だから, それでは) are describing, and interjections (わー, いただきます)
are feeling. Nouns and pronouns are set by hand from their meaning in NOUNS. Particles, the copula,
auxiliaries and names get no card, so no kind.
"""

KINDS = ("food", "place", "thing", "feeling", "doing", "describing", "time")
NO_CARD = ("particle", "copula", "auxiliary", "proper noun")

# Set by hand: every word whose pos starts with noun or pronoun.
NOUNS = {
    "food": "ramen asagohan pan sushi karee shiomusubi tamagokakegohan gohan otsumami karaage "
            "hanbaagu anko ningyouyaki reimen",
    "place": "mise eki konbini kuukan machi basho kankouchi koko",
    "thing": "haha onaka nanika densha tomodachi geemu shujinkou bosu anime oniichan tokoro reshipi "
             "minasan hito koto otaku kotoba nan kyoka shinkansen hou are boku kore watashi sore "
             "zenbu shuuden",
    "feeling": "yume bikkuri akogare omachikane funiki kanji",
    "doing": "shuuroku kankou arubaito hitokari basuketto",
    "describing": "ichiban shikou",
    "time": "maiasa yoru tsugi isshou kyou mukashi toki nando",
}
NOUN_KIND = {word: kind for kind, ids in NOUNS.items() for word in ids.split()}

# Words with a drawing of their own: Docs/langbang/icons/picker.html, ICONS.w_<id>, exported to
# LangBang/Resources/Assets.xcassets/Icons/icon-w_<id>.imageset.
ART = ("oishii", "saikou", "karaage", "kuukan", "taberu", "shiomusubi", "akogare", "gohan",
       "umai", "reshipi", "madamada", "tonikaku")

def has_card(word):
    return not word["pos"].startswith(NO_CARD)

def card_kind(word):
    pos = word["pos"]
    if not has_card(word):
        return None
    if pos.startswith(("noun", "pronoun")):
        return NOUN_KIND.get(word["id"])
    if "verb" in pos and not pos.startswith("adverb"):
        return "doing"
    if pos == "interjection":
        return "feeling"
    return "describing"

def apply(words):
    """Adds `cardKind` and `art` to the words that take them, in place."""
    for word in words:
        kind = card_kind(word)
        if kind:
            word["cardKind"] = kind
        if word["id"] in ART:
            word["art"] = f"w_{word['id']}"
    return words
