#!/usr/bin/env python3
"""Build lexo.sqlite from WordNet 3.1 dictionary files.

Downloads wn3.1.dict.tar.gz from Princeton (cached in tools/cache/),
parses the index.* / data.* / *.exc files, and produces an SQLite
database with this schema:

    words(id INTEGER PRIMARY KEY, lemma TEXT COLLATE NOCASE)
    senses(id INTEGER PRIMARY KEY, word_id, pos, definition, example)
    inflections(form TEXT, lemma TEXT)   -- "running" -> "run", etc.

Lookups are exact-match on an indexed, case-insensitive lemma column;
no FTS needed (<5ms per lookup, verified by tools/test_dictionary.py).

Usage:  python3 tools/build_dictionary.py [output.sqlite]
"""

import os
import re
import sqlite3
import sys
import tarfile
import urllib.request

WORDNET_URL = "https://wordnetcode.princeton.edu/wn3.1.dict.tar.gz"
TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
CACHE_DIR = os.path.join(TOOLS_DIR, "cache")
DICT_DIR = os.path.join(CACHE_DIR, "dict")

POS_FILES = {"noun": "n", "verb": "v", "adj": "a", "adv": "r"}
# Adjective satellites ('s') live in data.adj alongside 'a' synsets.


def ensure_wordnet():
    """Download and extract WordNet 3.1 if not already cached."""
    if os.path.isdir(DICT_DIR) and os.path.exists(os.path.join(DICT_DIR, "data.noun")):
        print(f"Using cached WordNet data in {DICT_DIR}")
        return
    os.makedirs(CACHE_DIR, exist_ok=True)
    tarball = os.path.join(CACHE_DIR, "wn3.1.dict.tar.gz")
    if not os.path.exists(tarball):
        print(f"Downloading {WORDNET_URL} ...")
        urllib.request.urlretrieve(WORDNET_URL, tarball)
    print("Extracting ...")
    with tarfile.open(tarball) as tf:
        tf.extractall(CACHE_DIR)


def data_lines(path):
    """Yield non-header lines from a WordNet dict file."""
    with open(path, encoding="latin-1") as f:
        for line in f:
            if line.startswith("  "):  # license header
                continue
            line = line.strip()
            if line:
                yield line


def split_gloss(gloss):
    """Split a WordNet gloss into (definition, first_example).

    Glosses look like:  definition; "example one"; "example two"
    Leading unquoted clauses are all part of the definition.
    """
    definition_parts = []
    example = None
    for part in gloss.split(";"):
        p = part.strip()
        if p.startswith('"'):
            if example is None:
                example = p.strip('"').strip()
        elif example is None:
            definition_parts.append(p)
    return "; ".join(definition_parts).strip(), example


def parse_data_file(path):
    """Return {synset_offset: (definition, example)} for one data.* file."""
    glosses = {}
    for line in data_lines(path):
        head, _, gloss = line.partition(" | ")
        offset = head.split(" ", 1)[0]
        glosses[offset] = split_gloss(gloss)
    return glosses


def parse_index_file(path):
    """Yield (lemma, [synset_offsets]) in sense-frequency order."""
    for line in data_lines(path):
        f = line.split()
        lemma = f[0].replace("_", " ")
        synset_cnt = int(f[2])
        p_cnt = int(f[3])
        offsets = f[4 + p_cnt + 2:]
        assert len(offsets) == synset_cnt, f"bad index line: {line[:60]}"
        yield lemma, offsets


VOWELS = set("aeiou")


def noun_inflections(lemma):
    if re.search(r"(s|x|z|ch|sh)$", lemma):
        yield lemma + "es"
    elif len(lemma) > 1 and lemma.endswith("y") and lemma[-2] not in VOWELS:
        yield lemma[:-1] + "ies"
    else:
        yield lemma + "s"


def verb_inflections(lemma):
    # third-person singular
    if re.search(r"(s|x|z|ch|sh)$", lemma):
        yield lemma + "es"
    elif len(lemma) > 1 and lemma.endswith("y") and lemma[-2] not in VOWELS:
        yield lemma[:-1] + "ies"
    else:
        yield lemma + "s"
    # -ing / -ed
    if lemma.endswith("e") and not lemma.endswith(("ee", "oe", "ye")):
        stem = lemma[:-1]
        yield stem + "ing"
        yield stem + "ed"
    elif lemma.endswith("y"):
        yield lemma + "ing"
        if len(lemma) > 1 and lemma[-2] not in VOWELS:
            yield lemma[:-1] + "ied"
        else:
            yield lemma + "ed"
    else:
        yield lemma + "ing"
        yield lemma + "ed"
        # consonant-vowel-consonant: also emit the doubled form (run -> running).
        # English doubling depends on stress, so emit both; spurious forms are
        # harmless because they're only reachable by looking them up.
        if re.search(r"[^aeiouwxy]$", lemma) and len(lemma) >= 3 \
                and lemma[-2] in VOWELS and lemma[-3] not in VOWELS:
            yield lemma + lemma[-1] + "ing"
            yield lemma + lemma[-1] + "ed"


def adj_inflections(lemma):
    if lemma.endswith("e"):
        yield lemma + "r"
        yield lemma + "st"
    elif len(lemma) > 1 and lemma.endswith("y") and lemma[-2] not in VOWELS:
        yield lemma[:-1] + "ier"
        yield lemma[:-1] + "iest"
    else:
        yield lemma + "er"
        yield lemma + "est"


RULE_INFLECTORS = {"noun": noun_inflections, "verb": verb_inflections,
                   "adj": adj_inflections}


def build(db_path):
    ensure_wordnet()

    if os.path.exists(db_path):
        os.remove(db_path)
    con = sqlite3.connect(db_path)
    con.executescript("""
        PRAGMA page_size = 4096;
        CREATE TABLE words (
            id INTEGER PRIMARY KEY,
            lemma TEXT NOT NULL COLLATE NOCASE
        );
        CREATE TABLE senses (
            id INTEGER PRIMARY KEY,
            word_id INTEGER NOT NULL REFERENCES words(id),
            pos TEXT NOT NULL,
            definition TEXT NOT NULL,
            example TEXT
        );
        CREATE TABLE inflections (
            form TEXT NOT NULL COLLATE NOCASE,
            lemma TEXT NOT NULL COLLATE NOCASE,
            PRIMARY KEY (form, lemma)
        ) WITHOUT ROWID;
    """)

    word_ids = {}  # lowercased lemma -> id

    def word_id(lemma):
        key = lemma.lower()
        if key not in word_ids:
            cur = con.execute("INSERT INTO words(lemma) VALUES (?)", (key,))
            word_ids[key] = cur.lastrowid
        return word_ids[key]

    n_senses = 0
    # Insert in n, v, a, r order so noun senses list first (matches Look Up).
    for pos, code in POS_FILES.items():
        glosses = parse_data_file(os.path.join(DICT_DIR, f"data.{pos}"))
        for lemma, offsets in parse_index_file(os.path.join(DICT_DIR, f"index.{pos}")):
            wid = word_id(lemma)
            for off in offsets:
                definition, example = glosses[off]
                con.execute(
                    "INSERT INTO senses(word_id, pos, definition, example) "
                    "VALUES (?,?,?,?)", (wid, pos, definition, example))
                n_senses += 1
        print(f"  {pos}: parsed ({len(glosses)} synsets)")

    # --- inflections: morphy exception files first (authoritative) ---
    before = con.total_changes
    for pos in POS_FILES:
        with open(os.path.join(DICT_DIR, f"{pos}.exc"), encoding="latin-1") as f:
            for line in f:
                parts = line.split()
                if len(parts) < 2:
                    continue
                form = parts[0].replace("_", " ")
                for lemma in parts[1:]:
                    lemma = lemma.replace("_", " ")
                    if lemma.lower() in word_ids:
                        con.execute(
                            "INSERT OR IGNORE INTO inflections(form, lemma) "
                            "VALUES (?,?)", (form, lemma.lower()))
    n_exc = con.total_changes - before

    # --- rule-generated inflections for single-word alphabetic lemmas ---
    before = con.total_changes
    cur = con.execute(
        "SELECT DISTINCT w.lemma, s.pos FROM words w JOIN senses s ON s.word_id = w.id "
        "WHERE s.pos IN ('noun','verb','adj')")
    for lemma, pos in cur.fetchall():
        if not lemma.isalpha():
            continue
        for form in RULE_INFLECTORS[pos](lemma):
            con.execute("INSERT OR IGNORE INTO inflections(form, lemma) VALUES (?,?)",
                        (form, lemma))
    n_rules = con.total_changes - before

    con.executescript("""
        CREATE INDEX idx_words_lemma ON words(lemma COLLATE NOCASE);
        CREATE INDEX idx_senses_word ON senses(word_id);
        ANALYZE;
        VACUUM;
    """)
    con.commit()

    n_words = con.execute("SELECT COUNT(*) FROM words").fetchone()[0]
    n_infl = con.execute("SELECT COUNT(*) FROM inflections").fetchone()[0]
    con.close()

    size_mb = os.path.getsize(db_path) / (1024 * 1024)
    print(f"\nBuilt {db_path}")
    print(f"  words:       {n_words:>9,}")
    print(f"  senses:      {n_senses:>9,}")
    print(f"  inflections: {n_infl:>9,}  ({n_exc:,} from *.exc, {n_rules:,} rule-generated)")
    print(f"  file size:   {size_mb:>9.1f} MB")


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.path.dirname(TOOLS_DIR), "lexo.sqlite")
    build(out)
