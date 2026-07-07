//  DictionaryStore.swift
//  Lexo — read-only SQLite3 wrapper around the bundled lexo.sqlite.
//  Target membership: Lexo app AND LexoLookup extension.
//
//  The database is opened read-only and queried lazily through prepared
//  statements — it is never loaded into memory, keeping the extension far
//  under its ~120MB ceiling. All methods are synchronous and cheap
//  (sub-millisecond, indexed exact-match lookups); call from the main
//  thread only.
//
//  Lookup algorithm (mirrors tools/test_dictionary.py, the reference
//  implementation validated by 35 passing assertions):
//    1. Trim whitespace/punctuation from both ends, lowercase.
//    2. If the result is a lemma in `words`, take its senses first.
//    3. Also resolve through `inflections` (running -> run, leaves ->
//       leaf + leave) and append those lemmas' senses.
//    4. Anything unresolvable returns [] — never throws, never crashes.

import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct Sense: Identifiable, Hashable {
    let id: Int64
    let lemma: String
    let pos: String        // "noun" | "verb" | "adj" | "adv"
    let definition: String
    let example: String?
}

final class DictionaryStore {
    private var db: OpaquePointer?
    private var lemmaStmt: OpaquePointer?
    private var inflectionStmt: OpaquePointer?
    private var sensesStmt: OpaquePointer?

    init?(databaseURL: URL) {
        guard sqlite3_open_v2(databaseURL.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
              prepare("SELECT lemma FROM words WHERE lemma = ?1 LIMIT 1", &lemmaStmt),
              prepare("SELECT lemma FROM inflections WHERE form = ?1", &inflectionStmt),
              prepare("""
                  SELECT s.id, w.lemma, s.pos, s.definition, s.example
                  FROM senses s JOIN words w ON w.id = s.word_id
                  WHERE w.lemma = ?1 ORDER BY s.id
                  """, &sensesStmt)
        else {
            sqlite3_close(db)
            db = nil
            return nil
        }
    }

    /// Opens the lexo.sqlite bundled with the current target (app or
    /// extension — each carries its own copy; no App Groups needed).
    static func bundled() -> DictionaryStore? {
        guard let url = Bundle.main.url(forResource: "lexo", withExtension: "sqlite") else {
            return nil
        }
        return DictionaryStore(databaseURL: url)
    }

    deinit {
        sqlite3_finalize(lemmaStmt)
        sqlite3_finalize(inflectionStmt)
        sqlite3_finalize(sensesStmt)
        sqlite3_close(db)
    }

    // MARK: - Lookup

    /// Strip surrounding punctuation/whitespace (including smart quotes)
    /// and lowercase. Interior characters are preserved, so "don't" and
    /// "look up" survive intact.
    static func normalize(_ word: String) -> String {
        let strip = CharacterSet.whitespacesAndNewlines
            .union(.punctuationCharacters)
            .union(.symbols)
        return word.trimmingCharacters(in: strip).lowercased()
    }

    func lookup(_ word: String) -> [Sense] {
        let query = Self.normalize(word)
        guard !query.isEmpty else { return [] }

        var lemmas: [String] = []
        if let direct = firstColumn(of: lemmaStmt, boundTo: query).first {
            lemmas.append(direct)
        }
        for lemma in firstColumn(of: inflectionStmt, boundTo: query)
        where !lemmas.contains(lemma) {
            lemmas.append(lemma)
        }
        return lemmas.flatMap(senses(forLemma:))
    }

    /// Resolve a raw Share-sheet selection: try the whole selection first
    /// (multi-word lemmas like "look up" are real entries), then fall back
    /// to its first word. Returns the display word actually looked up.
    func resolve(selection: String) -> (word: String, senses: [Sense]) {
        let cleaned = selection
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard !cleaned.isEmpty else { return ("", []) }

        let wordCount = cleaned.components(separatedBy: " ").count
        if wordCount <= 4 {
            let senses = lookup(cleaned)
            if !senses.isEmpty || wordCount == 1 {
                return (Self.normalize(cleaned), senses)
            }
        }
        let first = cleaned.components(separatedBy: " ")[0]
        return (Self.normalize(first), lookup(first))
    }

    // MARK: - Private

    private func prepare(_ sql: String, _ stmt: inout OpaquePointer?) -> Bool {
        sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
    }

    private func firstColumn(of stmt: OpaquePointer?, boundTo text: String) -> [String] {
        guard let stmt else { return [] }
        defer {
            sqlite3_reset(stmt)
            sqlite3_clear_bindings(stmt)
        }
        sqlite3_bind_text(stmt, 1, text, -1, SQLITE_TRANSIENT)
        var rows: [String] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let c = sqlite3_column_text(stmt, 0) {
                rows.append(String(cString: c))
            }
        }
        return rows
    }

    private func senses(forLemma lemma: String) -> [Sense] {
        guard let stmt = sensesStmt else { return [] }
        defer {
            sqlite3_reset(stmt)
            sqlite3_clear_bindings(stmt)
        }
        sqlite3_bind_text(stmt, 1, lemma, -1, SQLITE_TRANSIENT)
        var senses: [Sense] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let lemmaC = sqlite3_column_text(stmt, 1),
                  let posC = sqlite3_column_text(stmt, 2),
                  let defC = sqlite3_column_text(stmt, 3) else { continue }
            let example = sqlite3_column_text(stmt, 4).map { String(cString: $0) }
            senses.append(Sense(
                id: sqlite3_column_int64(stmt, 0),
                lemma: String(cString: lemmaC),
                pos: String(cString: posC),
                definition: String(cString: defC),
                example: example))
        }
        return senses
    }
}
