# What LangBang is missing

Research from 08-12-2026, after the red pass. The feed has the right parts. Three things are missing behind them: a picture of what the learner already knows, recall spread over days, and a point where a session ends. Ranked by how much each one would change the experience.

## Top ten, in the learner's words

| # | What the learner feels | What to build | Evidence | Size |
|---|---|---|---|---|
| 1 | "I can't tell if I'm getting better" | A count of words known, from words caught plus "I know this". Each clip says "You understood 6 of 7 words" as it loops, and the top bar shows words known instead of 0 | Migaku and LingQ build progress around a known-words count | M |
| 2 | "The clips don't get harder as I do" | Pick the next clip by how many of its words the learner already knows: around 95 to 98%, with one unknown | Hu and Nation (2000): 98% coverage for adequate understanding; a 2025 replication finds 90 to 98% works as a band | L |
| 3 | "Saved words come back once, then never" | Bring them back at growing gaps across days (1, 3, 7, 21), and count a catch only after a return a day or more later | Cepeda et al. (2006) on spacing; Language Reactor's PhrasePump | M |
| 4 | "I never have to remember anything" | When a saved word returns, blur its meaning and ask "Know it?", then mark yes or no | Karpicke and Roediger (2008): recall builds memory, rereading doesn't | M |
| 5 | "I'm reading, not listening" | Listen first: the clip plays once with no text, and the subtitles fade in on the loop | Captions in the target language help; subtitles in your own language hurt how you hear foreign speech (Mitterer and McQueen 2009) | S |
| 6 | "When am I done?" | After about ten clips, a recap: words met, caught, minutes listened, one clip to replay | Lingopie's quiz after 5 clicked words; Duolingo's end-of-lesson moment | S/M |
| 7 | "I understand it but can't say it" | Shadowing: record yourself over the line and play both back to back; pitch later | Hamada's shadowing studies; Migaku's pitch trainer; Busuu's listen and repeat | M |
| 8 | "Why open it tomorrow?" | One notification, only when something is due: "3 words you saved are back in today's clips" | Duolingo: the first seven days are where people leave; Mobbin's study of 859 streak designs | S/M |
| 9 | "I want this on my commute" | Audio only: line, pause, line again, screen locked | Satori Reader users ask for exactly this | M |
| 10 | "These don't sound like real people" | Real native clips behind the same clips.json shape | Peters and Webb (2018); early reviews of Doomersion complain about thin content | L, in progress |

## Quick wins, under a day each

- The "6 of 7 words known" line as a clip loops.
- Listen first, as a subtitle mode.
- Blur the meaning on a returning word until it's tapped.
- A recap card after ten clips.
- Export saved words to an Anki or Migaku deck with sentence, audio and a still. This is the strongest tie to Migaku, whose cards hold exactly those fields.

## Don't build

- Streaks you can lose, freezes, leagues, XP or hearts: they reward showing up, not understanding. Show minutes understood instead.
- Random rewards. Every burst stays tied to something the learner did.
- An AI chat tutor: expensive, off the idea, and it turns a feed into a lesson.
- English subtitles or romaji on by default.
- Comments or a social feed. Sharing a line is enough.
- Clips taken from TikTok or Instagram.

## Patterns to borrow

- Speak's lines hide the translation behind a toggle: https://mobbin.com/screens/fd3eca22-b486-45fd-b71e-e60dce3655ad
- Duolingo groups review by topic: https://mobbin.com/screens/f8f38286-b1c6-476d-bb7d-07451d397d64

## Sources

- Migaku: https://apps.apple.com/app/id1664096855 and https://migaku.com/starter-guide
- LingQ statistics: https://lingq-support.groovehq.com/help/understanding-lingq-statistics
- Language Reactor: https://chromewebstore.google.com/detail/language-reactor/hoombieeljmmljlkjmnheibnpciblicm
- Lingopie: https://www.fluentu.com/blog/reviews/lingopie/
- Satori Reader: https://apps.apple.com/app/id1382950847
- Duolingo streak research: https://blog.duolingo.com/duolingo-streak-research/
- Mobbin, streaks are about losing: https://mobbin.com/blog/streaks-are-about-losing-a-study-of-859-streak-designs.md
- Busuu listen and repeat: https://help.busuu.com/hc/en-gb/articles/19367617005970-Mastering-language-skills-through-speaking-practice
- Doomersion: https://www.ycombinator.com/companies/doomersion
- Hu and Nation, and the replication: https://nflrc.hawaii.edu/rfl/item-detail/654
- Schmitt et al. 2011: https://www.lextutor.ca/cover/papers/schmitt_etal_2011.pdf
- Peters and Webb 2018: https://ir.lib.uwo.ca/edupub/93
- Karpicke and Roediger 2008: https://pubmed.ncbi.nlm.nih.gov/18276894/
- Cepeda et al. 2006: https://pubmed.ncbi.nlm.nih.gov/16719566/
- Captions meta-analysis: https://www.mdpi.com/2079-8954/10/5/133/htm
- Shadowing review: https://journals.sagepub.com/doi/10.1177/0033688218771380
