//  DefinitionView.swift
//  Lexo — renders a word's senses; EVERY word in every definition and
//  example is tappable, driving the recursive drill-down.
//  Target membership: Lexo app AND LexoLookup extension.
//
//  Tappability is implemented with AttributedString links (lexo://w?q=word)
//  so text wraps naturally; LookupRootView intercepts the taps via an
//  OpenURLAction in the environment, so nothing ever leaves the sheet.

import SwiftUI

struct DefinitionView: View {
    let word: String
    let senses: [Sense]
    /// Show the one-time "tap any word" hint (first level only).
    var showHint = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if senses.isEmpty {
                    NotFoundCard(word: word)
                } else {
                    ForEach(lemmaGroups, id: \.lemma) { group in
                        lemmaSection(group)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(LexoTheme.paper)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(word)
                .font(.system(size: 34, weight: .semibold, design: .serif))
                .foregroundStyle(LexoTheme.ink)
            if showHint, !senses.isEmpty {
                Text("Tap any word below to look it up.")
                    .font(.footnote)
                    .foregroundStyle(LexoTheme.inkSecondary)
            }
        }
    }

    // Senses arrive ordered: the word's own senses first, then senses of
    // lemmas it inflects to ("building" -> noun building, then verb build).
    private var lemmaGroups: [(lemma: String, senses: [Sense])] {
        var groups: [(lemma: String, senses: [Sense])] = []
        for sense in senses {
            if let last = groups.indices.last, groups[last].lemma == sense.lemma {
                groups[last].senses.append(sense)
            } else {
                groups.append((sense.lemma, [sense]))
            }
        }
        return groups
    }

    @ViewBuilder
    private func lemmaSection(_ group: (lemma: String, senses: [Sense])) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if group.lemma != DictionaryStore.normalize(word) {
                HStack(spacing: 6) {
                    Rectangle()
                        .fill(LexoTheme.accent)
                        .frame(width: 3, height: 14)
                    Text("form of \(styledLemma(group.lemma))")
                        .font(.subheadline)
                        .foregroundStyle(LexoTheme.inkSecondary)
                }
                .padding(.top, 4)
            }
            ForEach(Array(group.senses.enumerated()), id: \.element.id) { index, sense in
                SenseRow(number: index + 1, sense: sense)
            }
        }
    }

    private func styledLemma(_ lemma: String) -> Text {
        Text(lemma)
            .font(.system(.subheadline, design: .serif).italic().weight(.semibold))
            .foregroundStyle(LexoTheme.accent)
    }
}

// MARK: - Single sense

private struct SenseRow: View {
    let number: Int
    let sense: Sense

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(number)")
                    .font(.system(.footnote, design: .serif).weight(.semibold))
                    .foregroundStyle(LexoTheme.accent)
                Text(sense.pos)
                    .font(.footnote.italic())
                    .foregroundStyle(LexoTheme.inkSecondary)
            }
            Text(TappableText.linkified(sense.definition))
                .font(.system(.body, design: .serif))
                .foregroundStyle(LexoTheme.ink)
                .lineSpacing(3)
            if let example = sense.example, !example.isEmpty {
                Text(TappableText.linkified("\u{201C}\(example)\u{201D}"))
                    .font(.system(.callout, design: .serif).italic())
                    .foregroundStyle(LexoTheme.inkSecondary)
                    .lineSpacing(2)
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(LexoTheme.hairline).frame(width: 2)
                    }
            }
        }
    }
}

// MARK: - Not found

struct NotFoundCard: View {
    let word: String
    var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(word.isEmpty ? "Nothing selected" : "\u{201C}\(word)\u{201D}")
                .font(.system(.title3, design: .serif).weight(.semibold))
                .foregroundStyle(LexoTheme.ink)
            Text(message ?? (word.isEmpty
                ? "Lexo couldn't read a word from the selection. Select a single word and try again."
                : "Not in the dictionary. It may be a name, a very common function word, or an unusual form — tap a crumb above to go back."))
                .font(.system(.callout, design: .serif))
                .foregroundStyle(LexoTheme.inkSecondary)
                .lineSpacing(3)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(LexoTheme.paperCard)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(LexoTheme.hairline))
        )
    }
}

// MARK: - Tappable text builder

enum TappableText {
    static let scheme = "lexo"

    private static let wordPattern =
        try! NSRegularExpression(pattern: "[A-Za-z]+(?:['\u{2019}-][A-Za-z]+)*")

    /// Every word becomes a lexo://w?q=word link; punctuation and spaces
    /// stay plain, so the paragraph wraps like ordinary text. Links keep
    /// the ink color — the whole point is that *everything* is tappable,
    /// so per-word decoration would just be noise.
    static func linkified(_ text: String) -> AttributedString {
        var result = AttributedString()
        let ns = text as NSString
        var cursor = 0
        for match in wordPattern.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            if match.range.location > cursor {
                result += AttributedString(
                    ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor)))
            }
            let word = ns.substring(with: match.range)
            var attributed = AttributedString(word)
            if let url = lookupURL(for: word) {
                attributed.link = url
                attributed.foregroundColor = LexoTheme.ink
            }
            result += attributed
            cursor = match.range.location + match.range.length
        }
        if cursor < ns.length {
            result += AttributedString(ns.substring(from: cursor))
        }
        return result
    }

    static func lookupURL(for word: String) -> URL? {
        guard let encoded = word.addingPercentEncoding(withAllowedCharacters: .alphanumerics) else {
            return nil
        }
        return URL(string: "\(scheme)://w?q=\(encoded)")
    }

    /// Inverse of lookupURL — returns the word if this is one of our links.
    static func word(from url: URL) -> String? {
        guard url.scheme == scheme,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let word = components.queryItems?.first(where: { $0.name == "q" })?.value,
              !word.isEmpty else {
            return nil
        }
        return word
    }
}
