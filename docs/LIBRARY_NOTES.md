# answer_library_v1.json: notes for review

212 pairs: anxiety 30, fear_of_future 30, overthinking 30, shame 31,
health_worries 30, money_worries 30, relationships 31.

## Where the content comes from

Every pair is lifted from SpeakLife's reviewed
`SpeakLife/SpeakLife/Preview Content/AffirmationData/declarationsv10.json`.
`verseText` is that entry's `bibleVerseText` and `verseReference` is its `book`,
copied character for character (a check script confirms every
verseText + verseReference pair appears verbatim in declarationsv10.json).
No Scripture was written, trimmed or edited for this file.

SpeakLife's `ThoughtCounterLibrary` has no pairs of its own. It picks from the
same declarationsv10.json, so it added no extra source material. Its filter was
reused: no Jesus-voice entries (`book == "Jesus"`), no book-study categories, no
entries without a verse, no dashes, first person only.

Categories used: anxiety, rest, godsprotection, mentalHealth (anxiety); fear,
hope, destiny, newSeason (fear_of_future); mentalHealth, rest, wisdom, grace,
anxiety (overthinking); grace, forgiveness, identity, innerHealing, hope,
destiny, newSeason (shame); health, wellness, destiny, anxiety (health_worries);
wealth, debt, work, destiny (money_worries); love, friendship, relationship,
marriage, forgiveness (relationships).

## Declarations: verbatim vs adapted

211 of 212 are SpeakLife `text` verbatim. One is adapted and needs the owner's
review:

- **hlt-014** (Exodus 23:25). The original was "God blesses my food and water,
  and every meal and every spoken word makes me stronger." "Every spoken word
  makes me stronger" reads as word-power or manifesting language that the verse
  doesn't support. Adapted to "God blesses my food and water and takes sickness
  away from me." That's what the verse says ("his blessing will be on your food
  and water. I will take away sickness from among you").

A few verbatim lines are two sentences (ovt-004, ovt-007, shm-003, shm-011,
shm-027, hlt-002, hlt-003, rel-001, rel-030). They were left alone under
CLAUDE.md rule 13, which says not to join two sentences that each land a blow.

Judgment calls to look over (verbatim, but close to a guardrail):

- mny-011 Proverbs 13:11 "my money grows", mny-012 Proverbs 21:5 "lead to
  profit", mny-018 Psalm 75:7 "My promotion comes from God". These are about
  diligence and God's hand, not prosperity gospel, but they do touch money
  outcomes. The other money lines were picked for provision, contentment and
  wise handling. Lines like "my bank account never runs dry", "abundance fills
  my home", tithe-for-return and "lend to many and borrow from none" were left
  out on purpose.
- fut-014 Habakkuk 2:3 "God's promise to me has an appointed time, and it comes
  on time." The verse is about a specific prophetic vision.
- hlt-025 Deuteronomy 7:15 "my immune system is strong". This is a covenant
  promise to Israel, and the line names a specific body system.
- rel-013 Proverbs 15:1 "my home stays full of peace". The verse promises it
  ("a gentle answer turns away wrath"), but the outcome partly rests on another
  person. Every other relationships line declares God's faithfulness or the
  speaker's own conduct and standing, and none promises that another person will
  change, stay or return.
- shm-020 has the reference "Philippians 3:13", but its verse text runs on into
  verse 14 ("I press on toward the goal..."). It was copied as SpeakLife has it.
  Consider correcting the reference to "Philippians 3:13-14" in SpeakLife first,
  then here.

## Translation (licensing TODO before launch)

`translation` is "NIV" on all 212 pairs. I checked each verse text against my
knowledge of the NIV (2011) wording. I am confident they are NIV, with these
caveats:

- Capitalization of the divine name is inconsistent in the source. The NIV
  prints LORD in small caps for the divine name, but many SpeakLife texts write
  "Lord" (for example anx-022 Exodus 14:14 and most texts drawn from the health
  category). The wording is NIV; only the casing differs.
- Many texts are partial verses: they start mid-sentence ("being confident of
  this...", "as far as the east...") or stop at a comma or semicolon (Psalm 31:15,
  Psalm 127:1, Hebrews 6:19). They are copied exactly as SpeakLife has them.
- declarationsv10.json is not all NIV. I saw NKJV wording (anxiety 2 Timothy 1:7
  "a sound mind", innerHealing and identity Ephesians 1:6 "accepted in the
  Beloved") and ESV wording (health Proverbs 3:8 "healing to your flesh and
  refreshment to your bones", rest Isaiah 54:10 "my steadfast love shall not
  depart"). Those entries were avoided or swapped out. They should be fixed or
  labeled in SpeakLife too.

Licensing must be confirmed before launch:

- The NIV is under copyright (Biblica, published by Zondervan/HarperCollins).
  Before a paid App Store release, confirm whether shipping 212 NIV verse texts
  in a subscription app falls under Biblica's free-quotation terms, or needs a
  written license. Also confirm the exact copyright notice to show in the app,
  for example in Settings or About. I have not checked the current terms; that
  needs a person to confirm with the publisher.
- The `BibleTranslation` enum offers NKJV, NIV and ESV in Settings. The library
  carries NIV text only. Offering NKJV or ESV needs per-translation verse texts
  and their own licenses (HarperCollins/Thomas Nelson for NKJV, Crossway for ESV)
  before that setting can do anything.
- SpeakLife ships the same texts, so whatever license covers SpeakLife may or may
  not extend to a second app. Confirm that too.

## How it was checked

A script kept outside the repo checks the following: the JSON is valid, has
exactly `version` and `pairs`, and every pair has exactly the seven
`AnswerPair` fields. It also confirms ≥25 pairs per topic, unique ids, that
topics are valid `Topic` raw values, and that every verseText + verseReference
appears verbatim in declarationsv10.json. Declarations have no em or en dashes
and are first person. There are no duplicate references within a topic, and no
pair of declarations in the same topic shares half or more of its content words.
Each pair has 5 to 12 lowercase keywords.
