# answer_library_v2.json: notes for review

225 pairs, 25 for each of the nine terrains (fear, condemnation, lack, rejection,
sickness, inadequacy, abandonment, confusion, lust), in English and Spanish.
This is the reviewed fallback described in mvp-spec.md, "Answer engine".

## Before launch: Spanish review required

**Every Spanish line in this file needs review by a native Spanish-speaking
believer before launch.** That covers all 225 Spanish rebukes, all 225 Spanish
declarations and all Spanish keywords. They were written in Spanish (informal
tú when speaking to the thing, first person for the speaker) rather than
translated word for word, but a native speaker has not read them yet. The
mvp-spec "Review before launch" step lists these 225 pairs explicitly.

Things the reviewer should look at closely:

- Gender. Declarations avoid adjectives that assume the speaker is male or
  female (no "soy perdonado", "soy amado", "soy escogido", "estoy seguro").
  Some lines read slightly roundabout because of this, for example "Dios me
  adoptó como suyo" instead of "soy hijo de Dios". Any adjective that agrees
  with a noun ("mi corazón está limpio", "obra ... hecha") is intentional.
- Keywords are written in Latin American Spanish (Mexico and U.S. usage:
  "quincena", "renta", "carro", "me corrieron"). Add regional variants if needed.
- Verse wording in the declarations follows the meaning of the verse, not the
  Reina-Valera 1909 spelling. The app shows the RV1909 text separately.

## Schema

`{"version":2,"pairs":[{id, terrain, reference, en:{rebuke, declaration},
es:{rebuke, declaration}, keywords:{en:[...], es:[...]}}]}`. ids are
`<terrain>-001` to `<terrain>-025`. `reference` is a USFM book code with
chapter:verse or a verse range (`PHP 4:6-7`).

## Sources

- SpeakLife `Packages/SpeakLifeKit/Sources/SpeakLifeCore/TakeItCaptive.swift`:
  the nine terrains, and the nine reviewed terrain rebukes. Five are used word
  for word as the first rebuke in their terrain (lack-001, rejection-001,
  sickness-001, confusion-001, lust-001). The fear one was replaced by the
  spec's example ("Fear, you have no hold on my future."). The rest became
  variants on the same pattern.
- SpeakLife `GuardThoughtWriter.swift` system prompt and
  `ThoughtClassifier.followsHouseRules` / `followsRebukeRules`: the rules every
  line was written and checked against.
- SpeakLife `thoughts.json` (the reviewed counter bank, 15 per terrain): verse
  choices and several declarations.
- SpeakLife `declarationsv10.json` and `CLAUDE.md` (declaration rules 1 to 15).
- This repo's `answer_library_v1.json` (anxiety-era pairs, now removed from
  the bundle; see git history): verse choices and
  declarations that still fit a terrain.
- No Spanish Take It Captive content exists in SpeakLife, so all Spanish is new.

## English declarations: reused vs written

Compared by word overlap against the three sources above:

- 16 are the same as a source line: 10 from declarationsv10.json, 5 from v1,
  1 from thoughts.json.
- 75 are close adaptations (most of the source's words kept): 55 from
  declarationsv10.json, 11 from v1, 9 from thoughts.json. Usual changes were
  merging two sentences into one, changing past or future to present, and
  removing a word the terrain's rebuke names.
- The other 134 are new.

Every rebuke apart from the five above is new. No rebuke repeats within a
terrain.

## How the lines were checked

Every verse was read in the bundled BSB before the declaration was written, so
the declaration says what that verse says. A Python check (kept outside the
repo) confirmed:

- valid JSON, 25 pairs per terrain, unique ids, no repeated reference within a
  terrain;
- every reference resolves in both `bible_bsb.json` and `bible_rv1909.json`;
- rebukes 4 to 12 words and addressed to the thing by name (no person, no
  "please" or other asking); declarations 10 to 18 words, one sentence, in both
  languages;
- no em or en dashes anywhere, and no hyphens in Spanish;
- English declarations contain I / my / me; Spanish declarations contain
  yo / mi / me / mis / mí / conmigo;
- no declaration contains its terrain's words for the thing (for example
  fear, afraid, worry, miedo, ansiedad), or the word its own rebuke names;
- every English declaration also passes SpeakLife's `followsHouseRules` lists
  (its low-thing words, its "alone" phrases and its hedges). Two lines were
  changed to pass: "the power of His might" (the app rejects "might") and a
  rebuke with "pleased" (the app's rebuke check matches "please" inside it);
- no two declarations in a terrain share 60% or more of their words;
- every pair passes a Python port of this repo's
  `CaptiveCore/Answers/HouseRules.swift` (`followsHouseRules` with the
  rebuke passed in, and `followsRebukeRules`) in both languages, as that file
  stood on 2026-12-12. If those rules change, run the library against them
  again.

Keywords: 5 to 12 per language, lowercase. Each pair has its own phrases for
the situation it covers; where a pair had fewer than 7, two of the terrain's
core words (for example "afraid", "miedo") were added so plain one-word
entries still reach the terrain.

## Judgment calls for the owner

- Covenant promises to Israel applied to the speaker, as SpeakLife already does:
  sickness-004 Exodus 15:26, sickness-013 Exodus 23:25, rejection-019
  Isaiah 62:4, lack-006 Isaiah 58:11.
- Promises of life where a person may be facing death: sickness-014
  Psalm 118:17 ("I live, and I tell everyone what the Lord has done") and
  sickness-024 Psalm 91:16 (long life). Both say what the verse says. Consider
  whether they should be served for terminal diagnoses.
- Prayers stated as answered: lack-019 Psalm 90:17 and lust-024
  Psalm 119:37 turn a psalmist's request into a present fact.
- Money lines are about needs met and contentment. Prosperity-style lines from
  the sources ("lend to many and borrow from none", tithe-for-return, "makes me
  rich") were left out. lack-014 (2 Corinthians 9:10, "He multiplies it")
  stays close to the verse's seed and harvest wording.
- condemnation-022 Luke 15:20 reads the prodigal's father as God, as SpeakLife
  and v1 do.
- No declaration promises that another person will change, return or believe.
  Lines for a parent, spouse or child who left (abandonment-008,
  rejection-019) declare only God's hold on the speaker.
