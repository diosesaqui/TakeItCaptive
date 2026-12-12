#!/usr/bin/env python3
"""Fail when a String Catalog is missing a translation.

Spec ("Localization: English and Spanish at launch"): CI fails on a string
missing its Spanish value. This reads every String Catalog (*.xcstrings) in
the repository, or the ones named on the command line, and exits 1 when any
key:

  - has no value in a required language (Spanish by default),
  - has a value whose state is not "translated" (for example "needs_review"
    or "new"), or an empty value,
  - is marked stale (no longer found in the code: delete it or use it),
  - uses format specifiers in a translation that its source text does not
    have (a "%@" where the English has "%lld" crashes or prints garbage).

Keys marked "shouldTranslate": false are skipped.

Python 3 standard library only. Usage:

    python3 scripts/check_strings.py                 # every catalog in the repo
    python3 scripts/check_strings.py path/a.xcstrings --languages es
"""

import argparse
import json
import os
import re
import sys
from collections import Counter

SKIP_DIRS = {".git", "build", "DerivedData", ".build", "node_modules", "Pods"}

# printf-style specifiers as Foundation reads them, plus %#@name@ substitutions.
SPECIFIER = re.compile(
    r"%(?:(\d+)\$)?"                      # optional position
    r"(?:#@(\w+)@"                        # substitution, %#@name@
    r"|[-+ 0#']*\d*(?:\.\d+)?"            # flags, width, precision
    r"(hh|h|ll|l|q|L|z|t|j)?"             # length
    r"([@dDiuUxXoOfeEgGcCsSpaAF%]))"      # conversion
)


def find_catalogs(root):
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS and not d.endswith(".xcodeproj")]
        for name in filenames:
            if name.endswith(".xcstrings"):
                yield os.path.join(dirpath, name)


def specifier_types(text, substitutions=None):
    """The kinds of argument a format string consumes, as a Counter:
    {"@": 2, "lld": 1}. "%%" is a literal percent and counts for nothing."""
    kinds = Counter()
    for match in SPECIFIER.finditer(text):
        _, substitution, length, conversion = match.groups()
        if substitution:
            spec = (substitutions or {}).get(substitution, {}).get("formatSpecifier", "@")
            kinds[normalize(spec)] += 1
        elif conversion != "%":
            kinds[normalize((length or "") + conversion)] += 1
    return kinds


def normalize(spec):
    """Treat the integer spellings Swift and Xcode use as one kind."""
    spec = spec.lstrip("%")
    if spec in {"d", "i", "ld", "li", "lld", "lli", "qd", "u", "lu", "llu", "zd", "zu"}:
        return "int"
    if spec in {"f", "lf", "Lf", "g", "e"}:
        return "float"
    return spec


def string_units(localization):
    """Yields (path, stringUnit) for every value in one language, walking
    plural/device variations and substitutions."""
    def walk(node, path):
        if not isinstance(node, dict):
            return
        if "stringUnit" in node:
            yield path, node["stringUnit"]
        for kind, cases in (node.get("variations") or {}).items():
            for case, child in cases.items():
                yield from walk(child, f"{path}/{kind}.{case}")
        for name, sub in (node.get("substitutions") or {}).items():
            yield from walk(sub, f"{path}/%#@{name}@")
    yield from walk(localization, "")


def is_subcount(small, big):
    return all(big.get(kind, 0) >= count for kind, count in small.items())


def check_catalog(path, languages):
    problems = []
    try:
        with open(path, encoding="utf-8") as handle:
            catalog = json.load(handle)
    except (OSError, json.JSONDecodeError) as error:
        return [f"{path}: cannot read the catalog: {error}"]

    source = catalog.get("sourceLanguage", "en")
    strings = catalog.get("strings")
    if not isinstance(strings, dict):
        return [f"{path}: no \"strings\" object"]

    for key, entry in sorted(strings.items()):
        if entry.get("shouldTranslate") is False:
            continue
        where = f"{os.path.relpath(path)}: {key!r}"
        if entry.get("extractionState") == "stale":
            problems.append(f"{where}: stale (no longer in the code; remove it or use it)")
        localizations = entry.get("localizations") or {}

        # What the source text consumes: the explicit source value if there
        # is one, else the key itself.
        source_loc = localizations.get(source)
        source_kinds = specifier_types(key)
        if source_loc:
            for _, unit in string_units(source_loc):
                kinds = specifier_types(unit.get("value", ""), source_loc.get("substitutions"))
                if sum(kinds.values()) > sum(source_kinds.values()):
                    source_kinds = kinds

        for language in languages:
            localization = localizations.get(language)
            if not localization:
                problems.append(f"{where}: no {language} value")
                continue
            units = list(string_units(localization))
            if not units:
                problems.append(f"{where}: {language} has no string value")
                continue
            substitutions = localization.get("substitutions")
            for subpath, unit in units:
                label = f"{where} [{language}{subpath}]"
                state = unit.get("state", "")
                value = unit.get("value", "")
                if state != "translated":
                    problems.append(f"{label}: state is {state or 'missing'!r}, not 'translated'")
                if not value.strip():
                    problems.append(f"{label}: empty value")
                # Variation strings inside a substitution use %arg for the
                # number; the top-level value carries the other arguments.
                kinds = specifier_types(value.replace("%arg", ""), substitutions)
                if not is_subcount(kinds, source_kinds):
                    problems.append(f"{label}: format specifiers {dict(kinds)} do not match the source's {dict(source_kinds)}")
    return problems


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("catalogs", nargs="*", help="String Catalogs to check (default: every *.xcstrings in the repo)")
    parser.add_argument("--languages", default="es", help="comma-separated languages every key must have (default: es)")
    args = parser.parse_args()

    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    catalogs = args.catalogs or sorted(find_catalogs(root))
    if not catalogs:
        print("check_strings: no String Catalogs found", file=sys.stderr)
        return 1
    languages = [language.strip() for language in args.languages.split(",") if language.strip()]

    problems = []
    total = 0
    for path in catalogs:
        problems += check_catalog(path, languages)
        try:
            with open(path, encoding="utf-8") as handle:
                total += len(json.load(handle).get("strings", {}))
        except (OSError, json.JSONDecodeError):
            pass

    if problems:
        print(f"check_strings: {len(problems)} problem(s) in {len(catalogs)} catalog(s):", file=sys.stderr)
        for problem in problems:
            print(f"  {problem}", file=sys.stderr)
        return 1
    print(f"check_strings: {total} keys in {len(catalogs)} catalog(s), every one has {', '.join(languages)}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
