#!/usr/bin/env python3
"""Tests for lexo.sqlite.

The lookup() helper here mirrors the algorithm DictionaryStore.swift will
implement: trim whitespace, strip surrounding punctuation, look up the
word case-insensitively as a lemma, ALSO resolve it through the
inflections table, and merge the senses (direct senses first).

Usage:  python3 tools/test_dictionary.py [path/to/lexo.sqlite]
"""

import os
import sqlite3
import string
import sys
import time

DB = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lexo.sqlite")

con = sqlite3.connect(f"file:{DB}?mode=ro", uri=True)

STRIP = string.punctuation + string.whitespace + "‘’“”"


def normalize(word):
    return word.strip(STRIP).lower()


def lookup(word):
    """Return list of (lemma, pos, definition, example) senses."""
    w = normalize(word)
    if not w:
        return []
    lemmas = []
    direct = con.execute("SELECT lemma FROM words WHERE lemma = ?", (w,)).fetchone()
    if direct:
        lemmas.append(direct[0])
    for (lemma,) in con.execute(
            "SELECT lemma FROM inflections WHERE form = ?", (w,)):
        if lemma not in lemmas:
            lemmas.append(lemma)
    senses = []
    for lemma in lemmas:
        senses += con.execute(
            "SELECT w.lemma, s.pos, s.definition, s.example FROM senses s "
            "JOIN words w ON w.id = s.word_id WHERE w.lemma = ? ORDER BY s.id",
            (lemma,)).fetchall()
    return senses


def poses(senses):
    return {s[1] for s in senses}


def lemmas(senses):
    return {s[0] for s in senses}


passed = failed = 0


def check(name, cond, detail=""):
    global passed, failed
    if cond:
        passed += 1
        print(f"  PASS  {name}")
    else:
        failed += 1
        print(f"  FAIL  {name}  {detail}")


print(f"Testing {DB} ({os.path.getsize(DB)/(1024*1024):.1f} MB)\n")

# --- plain lemma lookups ---
r = lookup("serendipity")
check("serendipity found", len(r) > 0)
check("serendipity is a noun", poses(r) == {"noun"}, str(poses(r)))
check("serendipity definition mentions discoveries",
      any("discoveries" in s[2] for s in r), r[0][2] if r else "no senses")

r = lookup("dog")
check("dog found with noun and verb senses", {"noun", "verb"} <= poses(r), str(poses(r)))
check("dog first sense is the canine",
      "Canis" in r[0][2] if r else False, r[0][2] if r else "no senses")

r = lookup("run")
check("run has both verb and noun senses", {"noun", "verb"} <= poses(r), str(poses(r)))

r = lookup("ephemeral")
check("ephemeral found as adjective", "adj" in poses(r), str(poses(r)))

check("multi-word lemma 'look up' found",
      "look up" in lemmas(lookup("look up")))

# --- capitalization and punctuation ---
check("capitalized 'Dog' resolves", len(lookup("Dog")) > 0)
check("all-caps 'EPHEMERAL' resolves", len(lookup("EPHEMERAL")) > 0)
check("trailing punctuation 'word.' resolves", len(lookup("word.")) > 0)
check("quoted “book” resolves", len(lookup("“book”")) > 0)
check("'word,' with comma resolves", len(lookup("word,")) > 0)

# --- rule-generated inflections ---
check("running -> run", "run" in lemmas(lookup("running")))
check("cities -> city", "city" in lemmas(lookup("cities")))
check("stopped -> stop (consonant doubling)", "stop" in lemmas(lookup("stopped")))
check("making -> make (e-drop)", "make" in lemmas(lookup("making")))
check("studied -> study (y -> ied)", "study" in lemmas(lookup("studied")))
check("boxes -> box", "box" in lemmas(lookup("boxes")))
check("happier -> happy", "happy" in lemmas(lookup("happier")))

# --- exception-file (morphy .exc) inflections ---
check("children -> child", "child" in lemmas(lookup("children")))
check("geese -> goose", "goose" in lemmas(lookup("geese")))
check("went -> go", "go" in lemmas(lookup("went")))
check("mice -> mouse", "mouse" in lemmas(lookup("mice")))
check("better -> good (irregular comparative)", "good" in lemmas(lookup("better")))
check("was -> be", "be" in lemmas(lookup("was")))
check("leaves -> leaf AND leave", {"leaf", "leave"} <= lemmas(lookup("leaves")),
      str(lemmas(lookup("leaves"))))

# --- direct lemma preferred over inflection when both exist ---
r = lookup("building")
check("building: own noun senses listed first",
      r and r[0][0] == "building", str(r[0]) if r else "no senses")
check("building: also resolves to verb 'build'", "build" in lemmas(r))

# --- misses return empty, never error ---
check("gibberish 'qzxwv' returns empty", lookup("qzxwv") == [])
check("gibberish 'asdfghjk' returns empty", lookup("asdfghjk") == [])
check("function word 'the' returns empty (not in WordNet)", lookup("the") == [])
check("empty string returns empty", lookup("") == [])
check("punctuation-only '...' returns empty", lookup("...") == [])

# --- performance: average lookup under 5ms ---
words = ["serendipity", "running", "dog", "ephemeral", "cities",
         "qzxwv", "better", "leaves", "book", "the"] * 10
t0 = time.perf_counter()
for w in words:
    lookup(w)
avg_ms = (time.perf_counter() - t0) / len(words) * 1000
check(f"average lookup {avg_ms:.3f}ms < 5ms", avg_ms < 5.0)

print(f"\n{passed} passed, {failed} failed")
sys.exit(1 if failed else 0)
