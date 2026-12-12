#!/usr/bin/env python3
"""Check the reviewed Storm mode library before it ships.

Reads TakeItCaptive/Resources/storm_library.json (or the file named on the
command line) and the two bundled Bibles, and exits 1 on any failure:

  - the JSON does not match the shape StormLibrary.swift decodes
    (version, storms[{category, name{en,es}, pairs[{id, reference,
    en{lie,declaration}, es{lie,declaration}}]}]);
  - the categories are not exactly the nine StormCategory raw values;
  - a storm has fewer than 20 pairs (a warning under 25);
  - an id is repeated, or is not "<category>-NN";
  - a reference does not parse as VerseReference does (USFM code from the
    66 books, "C:V" or "C:V-W" in one chapter), or any verse in it is
    missing or empty in bible_bsb.json or bible_rv1909.json;
  - a reference is repeated within a storm;
  - a lie breaks StormHouseRules.followsLieRules (2 to 14 words, at most 90
    characters) or has a dash;
  - a declaration breaks StormHouseRules.followsDeclarationRules, with the
    HouseRules word lists copied below;
  - a declaration is repeated within a language (compared the way
    StormHouseRules.validPairs does, by DeclarationMatcher.words).

The word lists are copies of HouseRules.swift. If that file changes, change
them here too.

Python 3 standard library only. Usage, from the repository root:

    python3 -I scripts/check_storm_library.py
    python3 -I scripts/check_storm_library.py path/to/storm_library.json
"""

import json
import os
import re
import sys
import unicodedata
from collections import Counter, defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RESOURCES = os.path.join(ROOT, "TakeItCaptive", "Resources")
DEFAULT_LIBRARY = os.path.join(RESOURCES, "storm_library.json")
BIBLES = {
    "en": os.path.join(RESOURCES, "Bible", "bible_bsb.json"),
    "es": os.path.join(RESOURCES, "Bible", "bible_rv1909.json"),
}

# StormModels.swift, StormCategory, in order.
CATEGORIES = ["fear", "health", "finances", "family", "marriage",
              "grief", "shame", "loneliness", "identity"]
MIN_PAIRS = 20
TARGET_PAIRS = 25
LANGUAGES = ("en", "es")

# VerseReference.swift, bookCodes.
BOOK_CODES = [
    "GEN", "EXO", "LEV", "NUM", "DEU", "JOS", "JDG", "RUT", "1SA", "2SA",
    "1KI", "2KI", "1CH", "2CH", "EZR", "NEH", "EST", "JOB", "PSA", "PRO",
    "ECC", "SNG", "ISA", "JER", "LAM", "EZK", "DAN", "HOS", "JOL", "AMO",
    "OBA", "JON", "MIC", "NAM", "HAB", "ZEP", "HAG", "ZEC", "MAL",
    "MAT", "MRK", "LUK", "JHN", "ACT", "ROM", "1CO", "2CO", "GAL", "EPH",
    "PHP", "COL", "1TH", "2TH", "1TI", "2TI", "TIT", "PHM", "HEB", "JAS",
    "1PE", "2PE", "1JN", "2JN", "3JN", "JUD", "REV",
]

# StormHouseRules.swift.
DECLARATION_WORDS = (10, 18)
LIE_WORDS = (2, 14)
MAX_LIE_CHARACTERS = 90

# HouseRules.swift, the lists StormHouseRules.followsDeclarationRules uses.
# (The low-thing lists are deliberately not used for storms: a storm
# declaration may speak to the storm by name.)
ENGLISH_FIRST_PERSON = {"i", "i'm", "i've", "i'll", "i'd", "my", "me", "mine", "myself"}
ENGLISH_FUTURE = ["i will", "i'll", "i shall", "i'm going to", "i am going to", "i'm gonna"]
ENGLISH_HEDGES = {"maybe", "hoping", "try", "trying", "might", "someday", "wish"}
ENGLISH_PETITIONS = ["please", "i pray", "i ask", "help me", "would you"]

SPANISH_FIRST_PERSON = {
    "yo", "mi", "mis", "me", "mio", "mia", "mios", "mias", "conmigo",
    "soy", "estoy", "tengo", "vivo", "camino", "recibo", "declaro",
    "descanso", "confio", "permanezco", "puedo", "hablo", "creo",
    "pertenezco", "habito", "llevo", "sigo", "ando", "duermo", "respiro",
    "doy", "levanto", "piso", "guardo", "venzo", "reino",
}
SPANISH_FUTURE = ["voy a", "vas a", "va a", "ire a"]
SPANISH_HEDGES = {"quizas", "quiza", "ojala", "intento", "intentando", "tratando", "podria"}
SPANISH_HEDGE_PHRASES = ["tal vez", "a lo mejor", "espero que", "trato de", "algun dia"]
SPANISH_PETITIONS = ["por favor", "te pido", "le pido", "te ruego", "ayudame",
                     "podrias", "oro para", "oro por"]

ID_PATTERN = re.compile(r"^([a-z]+)-(\d{2})$")


# ---------------------------------------------------------------- helpers

def has_dash(text):
    """HouseRules.hasDash: em dash, en dash, " - " or "--"."""
    return "—" in text or "–" in text or " - " in text or "--" in text


def raw_words(text):
    """HouseRules.rawWords: lowercased, accents kept, split on anything that
    is not a letter or an apostrophe, apostrophes trimmed from the ends."""
    text = unicodedata.normalize("NFC", text.lower().replace("’", "'"))
    words = []
    current = []
    for ch in text:
        if ch.isalpha() or ch == "'":
            current.append(ch)
        elif current:
            words.append("".join(current))
            current = []
    if current:
        words.append("".join(current))
    return [w.strip("'") for w in words if w.strip("'")]


def fold(word):
    """HouseRules.fold: accents and case folded ("ñ" reads as "n")."""
    decomposed = unicodedata.normalize("NFD", word.lower())
    return "".join(ch for ch in decomposed if unicodedata.category(ch) != "Mn")


def matcher_key(text):
    """DeclarationMatcher.words joined: folded, apostrophes dropped, every
    other non-letter, non-digit a space."""
    folded = fold(text)
    out = []
    for ch in folded:
        if ch in "'’‘`ʼ":
            continue
        out.append(ch if (ch.isalpha() or ch.isdigit()) else " ")
    return " ".join("".join(out).split())


def declaration_problems(declaration, language):
    """Every reason StormHouseRules.followsDeclarationRules would say no."""
    problems = []
    trimmed = declaration.strip()
    if not trimmed:
        return ["empty"]
    if has_dash(trimmed):
        problems.append("has a dash")
    raw = raw_words(trimmed)
    words = [fold(w) for w in raw]
    low, high = DECLARATION_WORDS
    if not low <= len(words) <= high:
        problems.append(f"{len(words)} words (needs {low} to {high})")
    word_set = set(words)
    padded = " " + " ".join(words) + " "

    def has(phrase):
        return (" " + phrase + " ") in padded

    if language == "en":
        if word_set.isdisjoint(ENGLISH_FIRST_PERSON):
            problems.append("not first person")
        found = [p for p in ENGLISH_FUTURE if has(p)]
        if found:
            problems.append(f"future tense ({', '.join(found)})")
        hedges = sorted(word_set & ENGLISH_HEDGES)
        if hedges:
            problems.append(f"hedge ({', '.join(hedges)})")
        found = [p for p in ENGLISH_PETITIONS if has(p)]
        if found:
            problems.append(f"asking, not declaring ({', '.join(found)})")
        if has("i hope") and not has("i hope for"):
            problems.append("hedge (i hope)")
    else:
        if word_set.isdisjoint(SPANISH_FIRST_PERSON):
            problems.append("not first person")
        found = [p for p in SPANISH_FUTURE if has(p)]
        if found:
            problems.append(f"future tense ({', '.join(found)})")
        futures = [w for w in raw if len(w) > 3 and w.endswith("ré")]
        if futures:
            problems.append(f"first-person future ({', '.join(futures)})")
        hedges = sorted(word_set & SPANISH_HEDGES)
        hedges += [p for p in SPANISH_HEDGE_PHRASES if has(p)]
        if hedges:
            problems.append(f"hedge ({', '.join(hedges)})")
        found = [p for p in SPANISH_PETITIONS if has(p)]
        if found:
            problems.append(f"asking, not declaring ({', '.join(found)})")
    return problems


def lie_problems(lie):
    """StormHouseRules.followsLieRules, plus no dashes."""
    problems = []
    trimmed = lie.strip()
    if not trimmed:
        return ["empty"]
    if len(unicodedata.normalize("NFC", trimmed)) > MAX_LIE_CHARACTERS:
        problems.append(f"{len(trimmed)} characters (at most {MAX_LIE_CHARACTERS})")
    count = len(raw_words(trimmed))
    low, high = LIE_WORDS
    if not low <= count <= high:
        problems.append(f"{count} words (needs {low} to {high})")
    if has_dash(trimmed):
        problems.append("has a dash")
    return problems


def parse_reference(text):
    """VerseReference(string): (book, chapter, verse, end) or None."""
    if not isinstance(text, str):
        return None
    parts = text.strip().split()
    if len(parts) != 2:
        return None
    book = parts[0].upper()
    location = parts[1].replace("–", "-").replace("—", "-")
    chapter_and_verses = location.split(":")
    if len(chapter_and_verses) != 2:
        return None
    try:
        chapter = int(chapter_and_verses[0])
        verses = chapter_and_verses[1].split("-")
        if not 1 <= len(verses) <= 2:
            return None
        first = int(verses[0])
        last = int(verses[1]) if len(verses) == 2 else first
    except ValueError:
        return None
    if book not in BOOK_CODES or chapter < 1 or first < 1 or last < first:
        return None
    return book, chapter, first, last


def verse_text(bible, ref):
    """BibleService.verseText: nil when any verse is missing or empty."""
    book, chapter, first, last = ref
    chapters = bible.get(book)
    if chapters is None or chapter - 1 >= len(chapters):
        return None
    verses = chapters[chapter - 1]
    parts = []
    for number in range(first, last + 1):
        if number - 1 >= len(verses):
            return None
        text = (verses[number - 1] or "").strip()
        if not text:
            return None
        parts.append(text)
    return " ".join(parts) if parts else None


# ---------------------------------------------------------------- checks

def check(path):
    failures = []
    warnings = []

    def fail(where, message):
        failures.append(f"{where}: {message}")

    try:
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle)
    except (OSError, ValueError) as error:
        return [f"{path}: cannot read JSON ({error})"], [], {}

    bibles = {}
    for language, bible_path in BIBLES.items():
        try:
            with open(bible_path, encoding="utf-8") as handle:
                bibles[language] = json.load(handle)["books"]
        except (OSError, ValueError, KeyError) as error:
            failures.append(f"{bible_path}: cannot read Bible ({error})")
    if failures:
        return failures, warnings, {}

    if not isinstance(data, dict):
        return ["top level: not an object"], warnings, {}
    if not isinstance(data.get("version"), int) or isinstance(data.get("version"), bool):
        fail("top level", "version is missing or not an integer")
    storms = data.get("storms")
    if not isinstance(storms, list):
        return failures + ["top level: storms is missing or not a list"], warnings, {}

    counts = {}
    seen_ids = set()
    declarations = {language: {} for language in LANGUAGES}
    reference_use = defaultdict(list)

    for index, storm in enumerate(storms):
        where = f"storms[{index}]"
        if not isinstance(storm, dict):
            fail(where, "not an object")
            continue
        category = storm.get("category")
        if category not in CATEGORIES:
            fail(where, f"unknown category {category!r}")
        where = f"storm {category}"
        if category in counts:
            fail(where, "category appears more than once")
        name = storm.get("name")
        if not isinstance(name, dict):
            fail(where, "name is missing or not an object")
        else:
            for language in LANGUAGES:
                if not isinstance(name.get(language), str) or not name[language].strip():
                    fail(where, f"name has no {language} value")
        pairs = storm.get("pairs")
        if not isinstance(pairs, list):
            fail(where, "pairs is missing or not a list")
            counts[category] = 0
            continue
        counts[category] = len(pairs)
        if len(pairs) < MIN_PAIRS:
            fail(where, f"{len(pairs)} pairs (needs at least {MIN_PAIRS})")
        elif len(pairs) < TARGET_PAIRS:
            warnings.append(f"{where}: {len(pairs)} pairs (target {TARGET_PAIRS})")

        storm_refs = {}
        for pair_index, pair in enumerate(pairs):
            pid = pair.get("id") if isinstance(pair, dict) else None
            pwhere = f"{category} {pid or f'pairs[{pair_index}]'}"
            if not isinstance(pair, dict):
                fail(pwhere, "not an object")
                continue
            if not isinstance(pid, str):
                fail(pwhere, "id is missing or not a string")
            else:
                match = ID_PATTERN.match(pid)
                if not match or match.group(1) != category:
                    fail(pwhere, f"id should look like {category}-01")
                if pid in seen_ids:
                    fail(pwhere, "id is repeated")
                seen_ids.add(pid)

            ref = parse_reference(pair.get("reference"))
            if ref is None:
                fail(pwhere, f"reference {pair.get('reference')!r} does not parse")
            else:
                usfm = f"{ref[0]} {ref[1]}:{ref[2]}" + (f"-{ref[3]}" if ref[3] != ref[2] else "")
                for language, bible in bibles.items():
                    if verse_text(bible, ref) is None:
                        bible_name = os.path.basename(BIBLES[language])
                        fail(pwhere, f"{usfm} has no text in {bible_name}")
                if usfm in storm_refs:
                    fail(pwhere, f"{usfm} is already used by {storm_refs[usfm]}")
                storm_refs[usfm] = pid
                reference_use[usfm].append(pid)

            extra = set(pair) - {"id", "reference", "en", "es"}
            if extra:
                warnings.append(f"{pwhere}: extra keys ignored by the app: {sorted(extra)}")

            for language in LANGUAGES:
                lines = pair.get(language)
                if not isinstance(lines, dict):
                    fail(pwhere, f"{language} is missing or not an object")
                    continue
                lie = lines.get("lie")
                declaration = lines.get("declaration")
                if not isinstance(lie, str):
                    fail(pwhere, f"{language} lie is missing")
                else:
                    for problem in lie_problems(lie):
                        fail(pwhere, f"{language} lie: {problem}: {lie!r}")
                if not isinstance(declaration, str):
                    fail(pwhere, f"{language} declaration is missing")
                    continue
                for problem in declaration_problems(declaration, language):
                    fail(pwhere, f"{language} declaration: {problem}: {declaration!r}")
                key = matcher_key(declaration)
                if key in declarations[language]:
                    fail(pwhere, f"{language} declaration repeats "
                                 f"{declarations[language][key]}: {declaration!r}")
                else:
                    declarations[language][key] = pid

    missing = [c for c in CATEGORIES if c not in counts]
    for category in missing:
        fail(f"storm {category}", "missing")

    shared = {ref: ids for ref, ids in reference_use.items() if len(ids) > 1}
    stats = {"counts": counts, "shared_references": shared,
             "unique_references": len(reference_use)}
    return failures, warnings, stats


def main(argv):
    path = argv[1] if len(argv) > 1 else DEFAULT_LIBRARY
    failures, warnings, stats = check(path)
    print(f"Storm library: {os.path.relpath(path, ROOT)}")
    counts = stats.get("counts", {})
    if counts:
        for category in CATEGORIES:
            if category in counts:
                print(f"  {category:<11} {counts[category]:>3} pairs")
        print(f"  total       {sum(counts.values()):>3} pairs, "
              f"{stats['unique_references']} distinct references")
        shared = stats["shared_references"]
        if shared:
            print(f"  {len(shared)} references are used in more than one storm (allowed):")
            for ref in sorted(shared):
                print(f"    {ref}: {', '.join(shared[ref])}")
    for warning in warnings:
        print(f"WARNING {warning}")
    for failure in failures:
        print(f"FAIL {failure}")
    print(f"{len(failures)} failures, {len(warnings)} warnings")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
