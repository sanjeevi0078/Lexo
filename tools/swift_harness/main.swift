//  tools/swift_harness/main.swift — macOS test harness for DictionaryStore.swift.
//  Compiles the REAL production file (Foundation + SQLite3 only, no UIKit)
//  and runs live lookups against lexo.sqlite. Mirrors the key assertions
//  in tools/test_dictionary.py so the Swift and Python implementations
//  are provably in agreement.
//
//  Build & run:
//    xcrun -sdk macosx swiftc LexoSources/DictionaryStore.swift \
//        tools/swift_harness/main.swift -o /tmp/lexotest && /tmp/lexotest lexo.sqlite

import Foundation

let dbPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "lexo.sqlite"
guard let store = DictionaryStore(databaseURL: URL(fileURLWithPath: dbPath)) else {
    print("FATAL: could not open \(dbPath)")
    exit(1)
}

var passed = 0, failed = 0
func check(_ name: String, _ cond: Bool, _ detail: String = "") {
    if cond { passed += 1; print("  PASS  \(name)") }
    else { failed += 1; print("  FAIL  \(name)  \(detail)") }
}
func lemmas(_ senses: [Sense]) -> Set<String> { Set(senses.map(\.lemma)) }
func poses(_ senses: [Sense]) -> Set<String> { Set(senses.map(\.pos)) }

print("Swift DictionaryStore harness — \(dbPath)\n")

// Plain lemmas
let serendipity = store.lookup("serendipity")
check("serendipity found", !serendipity.isEmpty)
check("serendipity definition mentions discoveries",
      serendipity.contains { $0.definition.contains("discoveries") })
check("dog has noun and verb senses", poses(store.lookup("dog")).isSuperset(of: ["noun", "verb"]))
check("ephemeral is an adjective", poses(store.lookup("ephemeral")).contains("adj"))
check("multi-word 'look up' found", lemmas(store.lookup("look up")).contains("look up"))

// Case and punctuation
check("capitalized 'Dog' resolves", !store.lookup("Dog").isEmpty)
check("all-caps 'EPHEMERAL' resolves", !store.lookup("EPHEMERAL").isEmpty)
check("'word.' with period resolves", !store.lookup("word.").isEmpty)
check("smart-quoted \u{201C}book\u{201D} resolves", !store.lookup("\u{201C}book\u{201D}").isEmpty)

// Inflections — rules and .exc
check("running -> run", lemmas(store.lookup("running")).contains("run"))
check("cities -> city", lemmas(store.lookup("cities")).contains("city"))
check("stopped -> stop", lemmas(store.lookup("stopped")).contains("stop"))
check("children -> child", lemmas(store.lookup("children")).contains("child"))
check("went -> go", lemmas(store.lookup("went")).contains("go"))
check("better -> good", lemmas(store.lookup("better")).contains("good"))
check("leaves -> leaf AND leave",
      lemmas(store.lookup("leaves")).isSuperset(of: ["leaf", "leave"]),
      "\(lemmas(store.lookup("leaves")))")
let building = store.lookup("building")
check("building: own senses first, build merged",
      building.first?.lemma == "building" && lemmas(building).contains("build"))

// Misses are graceful
check("gibberish 'qzxwv' -> empty", store.lookup("qzxwv").isEmpty)
check("'the' -> empty (not in WordNet)", store.lookup("the").isEmpty)
check("empty string -> empty", store.lookup("").isEmpty)
check("punctuation-only '...' -> empty", store.lookup("...").isEmpty)

// resolve(selection:) — the Share-sheet entry point
let phrase = store.resolve(selection: "  running   fast!  ")
check("resolve trims phrase to first word", phrase.word == "running", phrase.word)
check("resolve('look up') keeps multi-word lemma",
      store.resolve(selection: "look up").word == "look up")
check("resolve empty selection is graceful",
      store.resolve(selection: "  \n ").senses.isEmpty)

// Performance
let sample = ["serendipity", "running", "dog", "ephemeral", "cities",
              "qzxwv", "better", "leaves", "book", "the"]
let t0 = Date()
for _ in 0..<10 { for w in sample { _ = store.lookup(w) } }
let avgMs = -t0.timeIntervalSinceNow / 100 * 1000
check(String(format: "average lookup %.3fms < 5ms", avgMs), avgMs < 5)

print("\n\(passed) passed, \(failed) failed")
exit(failed == 0 ? 0 : 1)
