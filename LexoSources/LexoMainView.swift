//  LexoMainView.swift
//  Lexo — the container app's screen: a search field over the same lookup
//  UI the extension uses. Lets you exercise the whole dictionary flow
//  without going through the Share sheet.
//  Target membership: Lexo app ONLY.
//
//  Wire it up in LexoApp.swift:   WindowGroup { LexoMainView() }

import SwiftUI

struct LexoMainView: View {
    @State private var query = ""
    @State private var submitted: String?
    private let store = DictionaryStore.bundled()

    var body: some View {
        VStack(spacing: 0) {
            searchField
            if let submitted {
                LookupRootView(store: store, initialSelection: submitted)
                    .id(submitted)
            } else {
                placeholder
            }
        }
        .background(LexoTheme.paper.ignoresSafeArea())
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(LexoTheme.inkSecondary)
            TextField("Look up a word", text: $query)
                .font(.system(.body, design: .serif))
                .foregroundStyle(LexoTheme.ink)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onSubmit {
                    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty { submitted = trimmed }
                }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(LexoTheme.paperCard)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(LexoTheme.hairline))
        )
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private var placeholder: some View {
        VStack(spacing: 12) {
            Spacer()
            Text("Lexo")
                .font(.system(size: 40, weight: .bold, design: .serif))
                .foregroundStyle(LexoTheme.ink)
            Text("Definitions where every word\nis another doorway.")
                .font(.system(.body, design: .serif).italic())
                .foregroundStyle(LexoTheme.inkSecondary)
                .multilineTextAlignment(.center)
            Text("Select a word in any app \u{2192} Share \u{2192} Lexo")
                .font(.footnote)
                .foregroundStyle(LexoTheme.inkSecondary)
                .padding(.top, 8)
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    LexoMainView()
}
