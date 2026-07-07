//  BreadcrumbBar.swift
//  Lexo — horizontal trail of looked-up words; tap an earlier crumb to
//  pop back to it. Auto-scrolls so the newest crumb is always visible.
//  Target membership: Lexo app AND LexoLookup extension.

import SwiftUI

struct BreadcrumbBar: View {
    let trail: [String]
    let onSelect: (Int) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(trail.enumerated()), id: \.offset) { index, word in
                        if index > 0 {
                            Text("\u{203A}") // ›
                                .font(.system(.subheadline, design: .serif))
                                .foregroundStyle(LexoTheme.inkSecondary)
                        }
                        crumb(word, at: index)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
            .onChange(of: trail.count) {
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo(trail.count - 1, anchor: .trailing)
                }
            }
        }
        .background(LexoTheme.paper)
    }

    @ViewBuilder
    private func crumb(_ word: String, at index: Int) -> some View {
        let isCurrent = index == trail.count - 1
        Button {
            if !isCurrent { onSelect(index) }
        } label: {
            Text(word)
                .font(.system(.subheadline, design: .serif)
                    .weight(isCurrent ? .semibold : .regular))
                .foregroundStyle(isCurrent ? LexoTheme.accent : LexoTheme.inkSecondary)
                .lineLimit(1)
        }
        .buttonStyle(.plain)
        .id(index)
    }
}
