<div align="center">

# 📖 Lexo

### Definitions where every word is another doorway.

*A dictionary that never leaves your book.*

[![iOS 26](https://img.shields.io/badge/iOS-26-2B2B2B?style=for-the-badge&logo=apple&logoColor=FAF7F0)](#)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-100%25-C67B5C?style=for-the-badge&logo=swift&logoColor=FAF7F0)](#)
[![Offline](https://img.shields.io/badge/Offline-Always-2B2B2B?style=for-the-badge)](#)
[![Dependencies](https://img.shields.io/badge/Dependencies-Zero-C67B5C?style=for-the-badge)](#)
[![WordNet 3.1](https://img.shields.io/badge/WordNet-3.1-2B2B2B?style=for-the-badge)](#)

</div>

---

## ✨ The problem

You're deep in a novel. You look up **"ephemeral"** — and the definition says
*"lasting a markedly brief time."* Now you need to look up **"markedly"**. Apple's
Look Up can't do that. You close the book, open Safari, and twenty minutes later
you're watching videos about capybaras.

## 💡 The idea

**Lexo** lives in the iOS Share sheet. Select a word in *any* app — Apple Books,
Safari, Kindle, Notes — tap **Share → Lexo**, and a calm, paper-textured sheet
slides up with the definition. And here's the trick:

> **Every single word in the definition is tappable.**

Tap a word you don't know → it becomes the new definition. A breadcrumb trail
(`serendipity › discovery › perception`) tracks your descent, and one tap on any
crumb brings you back. Hit **Done** and you're back in your book, exactly where
you left it. No network. No account. No leaving.

---

## 🧭 How it works

```mermaid
flowchart LR
    A["📚 Select a word\nin any app"] --> B["Share sheet\n→ Lexo"]
    B --> C["ActionViewController\nextracts the selection"]
    C --> D["DictionaryStore\nSQLite, read-only,\nnever loaded into RAM"]
    D --> E["DefinitionView\nevery word is a link"]
    E -->|tap a word| D
    E --> F["BreadcrumbBar\nword › word › word"]
    F -->|tap a crumb| E
```

| | |
|---|---|
| 🔍 **147,478 words** | WordNet 3.1: 207,235 senses with examples |
| 🌱 **117,326 inflections** | *running → run*, *geese → goose*, *better → good* — rules **and** WordNet's morphy exception files |
| ⚡ **0.08 ms lookups** | indexed exact-match SQLite; the 29 MB database is paged from disk, never loaded |
| 🪶 **~120 MB-safe** | runs comfortably inside the iOS extension memory ceiling |
| 🔒 **Zero entitlements** | no App Groups, no capabilities — builds with a **free Apple ID** |
| 📴 **Fully offline** | not a single network call in the codebase |

---

## 🎨 Design language — paper & e-ink

| Swatch | Role | Hex |
|:---:|---|---|
| ![paper](https://img.shields.io/badge/%20%20%20%20%20%20%20%20-FAF7F0?style=flat-square) | Paper background | `#FAF7F0` |
| ![ink](https://img.shields.io/badge/%20%20%20%20%20%20%20%20-2B2B2B?style=flat-square) | Charcoal ink | `#2B2B2B` |
| ![terracotta](https://img.shields.io/badge/%20%20%20%20%20%20%20%20-C67B5C?style=flat-square) | Terracotta accent | `#C67B5C` |

Serif type throughout (New York via `.fontDesign(.serif)`). Tappable words are
deliberately **undecorated** — when everything is a link, decoration is noise.

---

## 🚀 Getting started

### 1 · Build the dictionary (one command)

```bash
python3 tools/build_dictionary.py     # downloads WordNet 3.1, builds lexo.sqlite (~29 MB)
python3 tools/test_dictionary.py     # 35 assertions — should print "35 passed, 0 failed"
```

> `lexo.sqlite` is committed to this repo, so you can skip this and go straight
> to Xcode.

### 2 · Create the Xcode project (~2 min, GUI only)

1. **File → New → Project → iOS App**, name `Lexo`, your Personal Team,
   bundle ID `com.<you>.lexo`, SwiftUI.
2. **File → New → Target → Action Extension**, name `LexoLookup`, embed in Lexo.
3. Build once to your iPhone to confirm signing works.

### 3 · Wire in the sources (~10 min, clicking)

Follow **[Lexo-Xcode-Setup.md](Lexo-Xcode-Setup.md)** — it covers target
membership for every file in `LexoSources/`, bundling `lexo.sqlite` into both
targets, the `NSExtensionActivationRule` plist block, and a troubleshooting
table.

### 4 · Run it

- **The app** — select the `Lexo` scheme, press ▶. Search any word; tap words
  inside definitions to drill down.
- **The extension** — select the `LexoLookup` scheme, press ▶, choose
  **Safari** as the host. Select a word on any page → **Share → Lexo**.
  Then try it in Apple Books. 📚

---

## 🗂 Repository layout

```
├── LexoSources/                 Swift sources (add to Xcode targets)
│   ├── DictionaryStore.swift      SQLite3 C-API wrapper — the engine
│   ├── DefinitionView.swift       tappable-everything definition UI
│   ├── BreadcrumbBar.swift        word › word › word trail
│   ├── LookupRootView.swift       navigation + tap routing
│   ├── ActionViewController.swift Share-sheet entry point (extension only)
│   ├── LexoMainView.swift         in-app search screen (app only)
│   └── LexoTheme.swift            the paper/ink/terracotta palette
├── tools/
│   ├── build_dictionary.py        WordNet 3.1 → lexo.sqlite
│   ├── test_dictionary.py         35-assertion reference test suite
│   └── swift_harness/main.swift   compiles the REAL DictionaryStore.swift
│                                  on macOS and runs 25 live checks
├── lexo.sqlite                  the dictionary (29 MB, reproducible)
└── Lexo-Xcode-Setup.md          click-by-click Xcode wiring guide
```

## ✅ Verification, not vibes

Every layer is tested with real, runnable checks:

| Layer | How | Result |
|---|---|---|
| Dictionary build | `tools/test_dictionary.py` | **35 / 35** ✔ |
| Swift lookup engine | macOS harness compiling the production `DictionaryStore.swift` | **25 / 25** ✔ |
| All Swift UI sources | `swiftc -typecheck` against the iOS 26 SDK | **0 errors, 0 warnings** ✔ |
| Lookup speed | timed in both suites | **≈ 0.08 ms** (budget: 5 ms) ✔ |

```bash
# re-run the Swift engine checks yourself:
xcrun -sdk macosx swiftc -O LexoSources/DictionaryStore.swift \
    tools/swift_harness/main.swift -o /tmp/lexotest && /tmp/lexotest lexo.sqlite
```

---

## 📜 Dictionary data

Definitions come from **[WordNet 3.1](https://wordnet.princeton.edu)**,
© Princeton University, used under the
[WordNet License](https://wordnet.princeton.edu/license-and-commercial-use).

<div align="center">

*Built for readers who fall down rabbit holes — and want a rope back up.* 🕳️🐇

</div>
