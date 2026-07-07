# Lexo — Xcode wiring checklist

Prerequisite: you've created the `Lexo` iOS App project (Personal Team,
bundle ID `com.sanjeevi.lexo`) with an embedded **Action Extension** target
named `LexoLookup`, and it builds to your iPhone.

Everything below is clicks only — no code edits except one plist block and
one line in `LexoApp.swift`.

---

## 1. Delete the template's ActionViewController

1. In the Project navigator, expand the **LexoLookup** group.
2. Right-click `ActionViewController.swift` → **Delete** → **Move to Trash**.
   (Ours replaces it — same class name, so `MainInterface.storyboard` keeps
   working untouched. Do NOT delete the storyboard.)

## 2. Add the shared source files (both targets)

1. **File → Add Files to "Lexo"…**
2. Navigate to `~/book/LexoSources/` and select these **five** files
   (⌘-click): `LexoTheme.swift`, `DictionaryStore.swift`,
   `DefinitionView.swift`, `BreadcrumbBar.swift`, `LookupRootView.swift`.
3. In the options at the bottom of the dialog:
   - ✅ **Copy items if needed**
   - If asked about folders: **Create groups** (not folder references —
     you need per-file target membership).
   - Under **Add to targets**: check **both** `Lexo` **and** `LexoLookup`.
4. Click **Add**.

## 3. Add the target-specific files

1. **File → Add Files to "Lexo"…** again → select
   `LexoSources/ActionViewController.swift`
   → targets: check **LexoLookup only** (uncheck Lexo) → Add.
2. **File → Add Files to "Lexo"…** again → select
   `LexoSources/LexoMainView.swift`
   → targets: check **Lexo only** → Add.

> If you forget a checkbox: select the file in the navigator, open the
> **File inspector** (right panel, ⌥⌘1), and fix **Target Membership** there.

## 4. Bundle the dictionary into BOTH targets

1. **File → Add Files to "Lexo"…** → select `~/book/lexo.sqlite`.
2. ✅ Copy items if needed; **Add to targets: check both `Lexo` and
   `LexoLookup`**. Click Add.
3. Verify: select the project → target **LexoLookup** → **Build Phases** →
   **Copy Bundle Resources** → `lexo.sqlite` is listed. Repeat for target
   **Lexo**. (No App Groups — each target carries its own copy, which is
   exactly what free-Apple-ID signing allows.)

## 5. Point the app at LexoMainView

Open `Lexo/LexoApp.swift` and make the body:

```swift
WindowGroup { LexoMainView() }
```

(You can delete the template's `ContentView.swift` or leave it; unused
either way.)

## 6. Set the extension's activation rule (text only, max 1 item)

1. In the **LexoLookup** group, right-click `Info.plist` →
   **Open As → Source Code**.
2. Find:
   ```xml
   <key>NSExtensionActivationRule</key>
   <string>TRUEPREDICATE</string>
   ```
3. Replace those two lines with:
   ```xml
   <key>NSExtensionActivationRule</key>
   <dict>
       <key>NSExtensionActivationSupportsText</key>
       <true/>
       <key>NSExtensionActivationSupportsAttachmentsWithMaxCount</key>
       <integer>1</integer>
   </dict>
   ```
   (`TRUEPREDICATE` is debug-only and shows Lexo for *everything*; this
   dict activates only for a single text selection.)

## 7. Name it "Lexo" in the Share sheet

1. Select the project → target **LexoLookup** → **General** tab.
2. Set **Display Name** to `Lexo` (otherwise the share sheet says
   "LexoLookup").

## 8. Signing sanity check

- Target **Lexo** → Signing & Capabilities → Team = your Personal Team,
  "Automatically manage signing" on, **zero capabilities listed**.
- Target **LexoLookup** → same. Its bundle ID should be
  `com.sanjeevi.lexo.LexoLookup` (auto-derived).
- First run on device: **Settings → General → VPN & Device Management** →
  trust your developer certificate if prompted.

## 9. Build & verify

**In-app first (fastest feedback):**
1. Scheme **Lexo** → your iPhone → Run.
2. Type `serendipity` in the search field → definition appears on paper
   background → tap the word **discoveries** in the definition → breadcrumb
   shows `serendipity › discovery` → tap **serendipity** in the breadcrumb
   to pop back.
3. Type `qzxwv` → graceful "not in the dictionary" card, no crash.

**Then the extension:**
1. Scheme **LexoLookup** → Run → Xcode asks for a host app → choose
   **Safari** (or Notes).
2. Select any single word on a page → **Share** (in the callout menu, maybe
   behind ›) → scroll the share sheet's action row → **Lexo**.
3. Verify: definition sheet appears; tapping words drills down; breadcrumb
   pops back; **Done** closes the sheet and returns to Safari.
4. Repeat inside **Apple Books**: select a word in a book → Share → Lexo.
5. Memory check: while the extension is up, Xcode **Debug navigator (⌘7) →
   Memory** — expect a few tens of MB, far under the ~120MB ceiling (the
   29MB sqlite is memory-mapped/paged by SQLite, never loaded).

## Troubleshooting

| Symptom | Fix |
|---|---|
| "Dictionary unavailable" card | `lexo.sqlite` missing from that target's **Copy Bundle Resources** (step 4). |
| Lexo absent from share sheet | Activation rule typo (step 6), or the host shared something that isn't text. Also check the action row, not the app row, and tap **Edit Actions…** to enable it the first time. |
| Crash on extension launch mentioning "key value coding-compliant" | A storyboard outlet points at a deleted property — our file keeps `imageView` and `done()` for this, so re-check you added *our* `ActionViewController.swift` to the LexoLookup target. |
| Undefined symbol `LexoTheme` / `Sense` when building LexoLookup | A shared file (step 2) is missing LexoLookup target membership — fix in the File inspector. |
| Free-account provisioning error | Personal Teams allow max 3 app IDs per 7 days; the app+extension counts as 2. Wait it out or reuse bundle IDs. |
