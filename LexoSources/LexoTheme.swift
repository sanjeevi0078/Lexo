//  LexoTheme.swift
//  Lexo — shared paper/e-ink design tokens.
//  Target membership: Lexo app AND LexoLookup extension.

import SwiftUI

enum LexoTheme {
    /// Off-white paper background (#FAF7F0)
    static let paper = Color(red: 250 / 255, green: 247 / 255, blue: 240 / 255)
    /// Deep charcoal text (#2B2B2B)
    static let ink = Color(red: 43 / 255, green: 43 / 255, blue: 43 / 255)
    /// Muted terracotta accent (#C67B5C)
    static let accent = Color(red: 198 / 255, green: 123 / 255, blue: 92 / 255)

    static let inkSecondary = ink.opacity(0.55)
    static let hairline = ink.opacity(0.12)
    /// Slightly deeper paper for cards (not-found, examples).
    static let paperCard = Color(red: 244 / 255, green: 239 / 255, blue: 228 / 255)
}
