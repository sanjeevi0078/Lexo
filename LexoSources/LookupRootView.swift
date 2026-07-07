//  LookupRootView.swift
//  Lexo — navigation container: owns the stack of looked-up words, the
//  breadcrumb, and the tap-to-drill-down routing.
//  Target membership: Lexo app AND LexoLookup extension.

import SwiftUI

struct LookupRootView: View {
    private struct Entry: Hashable {
        let word: String
        let senses: [Sense]
    }

    private let store: DictionaryStore?
    /// Non-nil when hosted by the Action extension; renders a Done button
    /// that calls completeRequest.
    private let onDone: (() -> Void)?

    @State private var trail: [Entry]

    init(store: DictionaryStore?, initialSelection: String, onDone: (() -> Void)? = nil) {
        self.store = store
        self.onDone = onDone
        let (word, senses) = store?.resolve(selection: initialSelection)
            ?? (DictionaryStore.normalize(initialSelection), [])
        _trail = State(initialValue: [Entry(word: word, senses: senses)])
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            BreadcrumbBar(trail: trail.map(\.word)) { index in
                withAnimation(.easeInOut(duration: 0.2)) {
                    trail = Array(trail.prefix(index + 1))
                }
            }
            Rectangle().fill(LexoTheme.hairline).frame(height: 1)

            if store == nil {
                missingDictionary
            } else if let current = trail.last {
                DefinitionView(word: current.word,
                               senses: current.senses,
                               showHint: trail.count == 1)
                    .id(trail.count)
                    .transition(.opacity)
            }
        }
        .background(LexoTheme.paper)
        .environment(\.openURL, OpenURLAction { url in
            guard let word = TappableText.word(from: url) else { return .systemAction }
            push(word)
            return .handled
        })
    }

    private func push(_ word: String) {
        guard let store else { return }
        let normalized = DictionaryStore.normalize(word)
        guard !normalized.isEmpty, normalized != trail.last?.word else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            trail.append(Entry(word: normalized, senses: store.lookup(word)))
        }
    }

    private var topBar: some View {
        HStack {
            Text("Lexo")
                .font(.system(.headline, design: .serif).weight(.bold))
                .foregroundStyle(LexoTheme.ink)
            Spacer()
            if let onDone {
                Button("Done", action: onDone)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(LexoTheme.accent)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 4)
    }

    private var missingDictionary: some View {
        ScrollView {
            NotFoundCard(
                word: "Dictionary unavailable",
                message: "lexo.sqlite is missing from this target's bundle. "
                    + "In Xcode, add it to the target's Copy Bundle Resources phase.")
                .padding(20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
