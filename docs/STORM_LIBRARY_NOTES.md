# storm_library.json: notes for review

`TakeItCaptive/Resources/storm_library.json` is the reviewed fallback library
for Storm mode (storm-spec, "Claude declaration engine"). It is used for the
free daily storm, when Claude takes longer than 8 seconds, when the phone is
offline, and when Claude declines. `StormLibrary.script(for:)` picks 4 to 6
pairs from one storm at random, preferring pairs the player has not seen
recently.

## Before launch: Spanish review required

**Needs review by a native Spanish-speaking believer before launch.** That
covers all 225 Spanish lies, all 225 Spanish declarations and the nine Spanish
storm names. The lines were written in Spanish rather than translated word for
word: informal tú where the storm speaks to the player, first person for the
declaration, Latin American usage. No native speaker has read them yet.

Things the reviewer should look at closely:

- Gender. Declarations avoid adjectives that assume the speaker is male or
  female (no "soy amado", "estoy limpio", "soy escogido", "fui comprado",
  "soy hijo"). Some lines are a little roundabout because of this ("Dios me
  escogió", "soy de la familia de Dios", "Dios me tiene presente"). Lies may
  use the generic masculine ("Tu hijo está demasiado lejos"); two declarations
  do too ("Ningún hijo mío" family-06, "este hijo mío" family-19).
- "Pareja" is used for spouse in the Marriage storm (marriage-10, -13, -14,
  -24). Some readers may prefer "cónyuge" or "esposo/esposa".
- Declarations say "el Señor" where the RV1909 says "Jehová", and follow the
  verse's meaning rather than its 1909 wording (fear-02 "dominio propio" where
  RV1909 has "templanza"). The app shows the RV1909 text separately.
- The app rejects any word of 4+ letters ending in "ré", so first-person
  preterites like "sembré" are avoided too ("he sembrado", family-07).

## Counts

| Storm | en name | es name | Pairs |
|---|---|---|---|
| fear | Fear and anxiety | Miedo y ansiedad | 25 |
| health | Health | Salud | 25 |
| finances | Finances | Finanzas | 25 |
| family | Family and children | Familia e hijos | 25 |
| marriage | Marriage | Matrimonio | 25 |
| grief | Grief | Duelo | 25 |
| shame | Shame | Vergüenza | 25 |
| loneliness | Loneliness | Soledad | 25 |
| identity | Who I am | Quién soy | 25 |

225 pairs and 225 different references: no verse is used twice anywhere in
the library. Ids run `fear-01` to `identity-25`.

## Rules every pair follows

- Lie: in the storm's voice, 2 to 14 words, at most 90 characters. Never
  cruel or graphic, never mocking a body or a person, no profanity, nothing
  about self-harm or wanting to die.
- Reference: USFM `BOOK C:V` or `BOOK C:V-W` in one chapter, with non-empty
  text in both `bible_bsb.json` and `bible_rv1909.json`. Every verse was read
  in both Bibles before its declaration was written, so that the declaration
  does not claim more than the verse says.
- Declaration (both languages): first person, present tense, 10 to 18 words
  (`HouseRules.rawWords`), no "please", "I pray", "I ask", "help me", "I will",
  "I'll", "I'm going to", "maybe", "try", "hope" as a hedge (Spanish: "por
  favor", "te pido", "ayúdame", "voy a", "seré", "quizás", "ojalá", "tal vez" and
  the rest of `HouseRules`), no em dash, en dash, " - " or "--". It may speak
  to the storm by name ("Fear, you have no place here, because God is with me
  and He holds me up.").
- No declaration repeats within a language.
- Sensitivity: Health declares God's presence, care and healing as Scripture
  states it, never a cure or a date, and never against treatment (health-16 is
  about wisdom for care decisions). Family and Marriage speak to fear and
  strife, never to a spouse or child, and never promise another person will
  change. Grief never rushes the griever or blames them, and claims nothing
  about the faith of the one who died. Shame is grace and no condemnation.
  Finances is provision and peace, not a wealth guarantee (no tithe-test or
  prosperity verses).

## Running the checker

```
python3 -I scripts/check_storm_library.py
python3 -I scripts/check_storm_library.py path/to/storm_library.json
```

Python 3 standard library only. It checks the JSON shape `StormLibrary`
decodes, the nine categories, at least 20 pairs per storm (warning under 25),
ids, references in both Bibles, no repeated reference within a storm, the lie
rules, `StormHouseRules.followsDeclarationRules` with the `HouseRules` word
lists copied in, and repeated declarations. It prints a report and exits 1 on
any failure. If `HouseRules.swift` or `StormHouseRules.swift` changes, update
the copies at the top of the script. Current result: 0 failures, 0 warnings.

## Pairs to look at closely before launch

For a pastor:

- health-03 (ISA 53:5), health-07 (1PE 2:24): "by His stripes I am healed".
  Scripture's wording, but check it reads as Scripture's promise and not a
  promised cure.
- health-14 (ROM 8:11): the verse is often read as future resurrection; the
  declaration says the Spirit "gives life to my body" now.
- health-21 (LUK 4:39): speaks to sickness with authority; check it promises
  no outcome.
- family-02 (ISA 54:13), family-08 (ISA 49:25), family-17 (PHP 1:6): promises
  about children and family, worded as entrusting them to God. Check none
  promises that a child will change.
- family-14 (NUM 6:24-26), family-15 (PSA 121:3): "you" promises spoken over
  children and family.
- family-19 (PSA 139:13): lie "This child came at the wrong time." Tender for
  unplanned pregnancy or adoption.
- marriage-08 (1PE 4:8), marriage-12 (MAT 18:20), marriage-24 (JAS 4:7): "love
  covers a multitude of sins" and "the enemy is not my spouse" could be heard
  wrongly by someone in an abusive marriage. Nothing in the storm tells anyone
  to stay, but please read the whole Marriage storm with abuse in mind.
- marriage-11 (JOL 2:25): restoration promise to Israel applied to a marriage.
- grief-03 (REV 21:4), grief-05 (JHN 11:25), grief-12 (1CO 15:55): future hope
  and speaking to Death; check the tone for someone in fresh grief.
- grief-14 (LAM 3:31-33): lie "God is punishing you with this."
- loneliness-09 (PRO 18:24): reads the "friend closer than a brother" as Jesus,
  the traditional reading but not in the verse.
- loneliness-22 (ISA 49:16), identity-11 (JER 1:5): words to Zion and to
  Jeremiah applied to the believer.
- identity-21 (EPH 1:6): "accepted in the Beloved" is the KJV wording; the BSB
  shown in the app says "freely given us in the Beloved One".

For the Spanish reviewer:

- shame-06 (MIC 7:19): "no salgo a pescarlos" carries the "I do not go fishing
  for them" picture; check it lands in Spanish.
- shame-13 (LUK 15:22): "vuelvo a casa como familia, no como siervo" avoids
  "hijo"; check it reads naturally.
- identity-05 (JHN 1:12): "me dio potestad de llamar Padre a Dios" follows the
  RV1909 "potestad"; maybe too formal.
- marriage-06: lie "se va a llevar su amor", where "su" can be read as "your"
  or "their".
- grief-19 (PSA 46:10): "Puedo detenerme" for "be still", chosen over "estar
  quieto/a" for gender.
