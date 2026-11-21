# Saved Appearance Presets Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship named local appearance presets with explicit management, chronological screenshot Undo/Redo, and the approved editor popover.

**Architecture:** Keep preset values and screenshot history in FreeshotsCore, disk persistence and observable coordination in the app, and preset views in their own file. The existing MarkupDocument remains the editor state owner and gains appearance history; CaptureCoordinator forwards its existing appearance binding to that document. This plan is independent of recapture and should ship first.

**Tech Stack:** Swift 6.2, SwiftUI/AppKit, Observation, Foundation atomic file writes, Swift Testing; existing Swift Package targets, no dependencies.

**Spec:** [Approved design](../specs/2026-11-21-presets-and-recapture-design.md); stories S-022–S-026 in [STORIES.md](../../STORIES.md).

## Global Constraints

- “Use macOS 26+, the existing Screen Recording permission, and local storage. Add no network requests, accounts, uploads, sync, or telemetry.”
- “Presets contain styling values only. Recapture targets contain identity and geometry only, in memory.”
- “Do not add a screenshot library, preset exchange, preset-specific shortcuts, timed recapture variants, automatic periodic capture, or annotation templates.”
- Names are trimmed, contain 1–60 characters, and are unique using case-insensitive comparison. Preserve creation order.
- Presets contain every ScreenshotAppearance field; exclude screenshot pixels, crop, marks, markup settings, filename, window shadow, target identity, and interface appearance.
- Keep existing `screenshotAppearance` values unchanged during upgrade. Continue using that preference for working appearance; save the optional source UUID under `screenshotAppearanceSourcePresetID`.
- Execute only after plan review. During implementation apply the repository's BAMA Swift, UX, layout, testing, and build guidance. Verification uses `build/Freeshots.app`; do not use `--install` or replace an installed app.

## Review Focus

- Corrupt or future-version preset storage must remain byte-for-byte intact; Task 1 exercises mutation refusal until a successful load.
- A renamed source, deleted source, and identical-looking unrelated preset must not confuse active-state tracking; Tasks 2–3 test UUID identity and value comparison.
- Deletion Undo after switching screenshots must not reapply styling or steal the new screenshot's source; Task 3 tests editor generation and revision guards.
- Slider drags followed by markup, crop, and Undo must restore one chronological state sequence; Task 2 tests coalescing and redo invalidation.
- Naming and management must work without hover, with long Unicode names, and in the blank permission editor; Task 4 has explicit keyboard/VoiceOver and state checks.

## File Map

| File | Responsibility |
|---|---|
| Create `Sources/FreeshotsCore/AppearancePreset.swift` | Preset/payload values, name validation and stable ordering |
| Create `Sources/FreeshotsCore/ScreenshotEditHistory.swift` | Full screenshot history snapshots and undo/redo operations |
| Create `Sources/Freeshots/AppearancePresetStore.swift` | Versioned local file storage and transactional replacement |
| Create `Sources/Freeshots/AppearancePresetController.swift` | Management transactions, source state, one library Undo |
| Create `Sources/Freeshots/AppearancePresetsView.swift` | Popover, generic previews, naming sheet and row menus |
| Create `Sources/Freeshots/EditorMenuCommands.swift` | Format menu entry points; later extended by recapture |
| Modify `Sources/Freeshots/Markup.swift` | MarkupDocument history integration; retain canvas behavior |
| Modify `Sources/Freeshots/App.swift` | Initial load, persistence callback, image generation, scene commands and preview fixtures |
| Modify `Sources/Freeshots/ContentView.swift` | Presets toolbar entry; route all style controls through history |
| Modify `Package.swift` | Add app test target `FreeshotsAppTests` depending on `Freeshots` |
| Create core/app tests listed below | Value, history, storage and controller checks |

## Task 1: Preset values and transactional storage

**Files:** Create `AppearancePreset.swift`, `AppearancePresetStore.swift`, `Tests/FreeshotsCoreTests/AppearancePresetTests.swift`, `Tests/FreeshotsAppTests/AppearancePresetStoreTests.swift`; modify `Package.swift`.

**Interfaces:**
- Core: `AppearancePreset: Identifiable, Codable, Equatable, Sendable` with `id: UUID`, `name: String`, `appearance: ScreenshotAppearance` and `init(id: UUID = UUID(), name: String, appearance: ScreenshotAppearance)`.
- Core: `AppearancePresetPayload: Codable, Equatable, Sendable` with `version: Int` (1), `presets: [AppearancePreset]`, and `init(version: Int = 1, presets: [AppearancePreset] = [])`.
- Core: `PresetNameError: Error, Equatable` cases `empty`, `tooLong`, `duplicate`; `AppearancePreset.validatedName(_ proposed: String, existing: [AppearancePreset], excluding id: UUID? = nil) throws -> String`.
- App: `@MainActor protocol AppearancePresetStoring { func load() throws -> AppearancePresetPayload; func save(_ payload: AppearancePresetPayload) throws }`.
- App: `AppearancePresetStore.init(url: URL)`; conforms to that protocol. Default URL is Application Support/Freeshots/AppearancePresets.json. Working appearance and source preference remain separate from the library file.

- [ ] **Step 1 — Add failing checks.** In `AppearancePresetTests.swift`, test `presetRoundTrip()` with all nine appearance properties and assert decoded equality; `presetNameRules()` includes the assertions below and a same-UUID case-only rename. Count Swift Characters, not UTF-8 bytes. In app tests, `storeRetainsCorruptAndFutureData()` asserts original bytes survive load failure and rejected save; `storePreservesPreviousOnWriteFailure()` asserts the prior file and loaded snapshot remain unchanged. Use a temporary directory and injected write failure, never real preferences.

```swift
#expect(try AppearancePreset.validatedName("  Docs  ", existing: []) == "Docs")
#expect(throws: PresetNameError.empty) {
    try AppearancePreset.validatedName("  ", existing: [])
}
#expect(throws: PresetNameError.tooLong) {
    try AppearancePreset.validatedName(String(repeating: "a", count: 61), existing: [])
}
let docs = AppearancePreset(name: "Docs", appearance: .defaults)
#expect(throws: PresetNameError.duplicate) {
    try AppearancePreset.validatedName("docs", existing: [docs])
}
```
- [ ] **Step 2 — Confirm failure.** Run `swift test --filter 'presetRoundTrip|presetNameRules|storeRetainsCorruptAndFutureData|storePreservesPreviousOnWriteFailure'`; expect missing-type failures until the interfaces exist.
- [ ] **Step 3 — Implement the declared interfaces.** Trim and validate names centrally. Treat a missing file as an empty library; validate version, unique UUIDs, names and decoded appearance before accepting existing data. Retain failed/unknown data and prohibit mutations after an unsuccessful load. Write atomically before replacing the in-memory committed snapshot. Provide a test-only injectable file-write closure through an internal initializer.
- [ ] **Step 4 — Verify.** Repeat Step 2; expect all selected tests to pass. Check that encoded preset JSON contains no image, crop, mark, interface-appearance, or target fields.
- [ ] **Step 5 — Commit.** Commit only this task's model, store, package and test files with `feat: add local appearance preset storage`.

## Task 2: Shared screenshot appearance history

**Files:** Create `ScreenshotEditHistory.swift`, `Tests/FreeshotsCoreTests/ScreenshotEditHistoryTests.swift`, `Tests/FreeshotsAppTests/MarkupDocumentHistoryTests.swift`; modify `Markup.swift`, `App.swift`, `ContentView.swift`.

**Interfaces:**
- Core: `ScreenshotEditState: Equatable, Sendable` with `annotations: [ScreenshotMark]`, `cropRect: CGRect`, `appearance: ScreenshotAppearance`, `sourcePresetID: UUID?`; memberwise public initializer.
- Core: `ScreenshotEditHistory.init()`, `record(_ previous: ScreenshotEditState)`, `undo(current: ScreenshotEditState) -> ScreenshotEditState?`, `redo(current: ScreenshotEditState) -> ScreenshotEditState?`, `reset()`; mutating functions and read-only `canUndo`, `canRedo`.
- App: MarkupDocument exposes read-only `appearance`, `sourcePresetID`, `appearanceRevision: UInt64`, `editorGeneration: UUID`; `setAppearance(_:sourcePresetID:)`, `restoreWorkingAppearance(_:sourcePresetID:)`, `beginAppearanceChange()`, `endAppearanceChange()`, and `setSourcePresetWithoutHistory(_ id: UUID?)`.
- App: `onWorkingAppearanceChange: ((ScreenshotAppearance, UUID?) -> Void)?` notifies initial explicit changes, Undo and Redo. `restoreWorkingAppearance` is initialization-only and adds no history. Existing `reset()` starts a new editor generation, clears markup/crop/history, and retains working appearance/source.
- Preserve existing `MarkupDocument.undo()`, `redo()`, `beginUndoGroup()` callers. CaptureCoordinator's existing writable `appearance` becomes a forwarding property; its setter retains the current source. Reset Appearance explicitly passes a nil source.

- [ ] **Step 1 — Add failing checks.** `interleavedScreenshotHistory()` records a preset, arrow, and crop; successive Undo restores crop, then marks, then the old appearance/source. `appearanceDragCoalesces()` performs ten `setAppearance` calls within begin/end and expects one step; a no-op drag creates no step. `newEditInvalidatesRedo()` checks redo after Undo then a new style change. `imageResetPreservesWorkingAppearance()` asserts a new generation, retained appearance/source, and empty marks/crop/history. `workingAppearancePersistsOnUndo()` spies on the callback and asserts the restored value is published exactly once.

```swift
let before = ScreenshotEditState(annotations: [], cropRect: CGRect(x: 0, y: 0, width: 1, height: 1),
                                 appearance: .defaults, sourcePresetID: nil)
let styled = ScreenshotEditState(annotations: [], cropRect: before.cropRect,
                                 appearance: ScreenshotAppearance(padding: 96), sourcePresetID: UUID())
var history = ScreenshotEditHistory()
history.record(before)
#expect(history.undo(current: styled) == before)
#expect(history.redo(current: before) == styled)
```
- [ ] **Step 2 — Confirm failure.** Run `swift test --filter 'interleavedScreenshotHistory|appearanceDragCoalesces|newEditInvalidatesRedo|imageResetPreservesWorkingAppearance|workingAppearancePersistsOnUndo'`; expect missing interfaces or old markup-only behavior.
- [ ] **Step 3 — Implement history and routing.** Replace the private MarkupHistoryState with the core snapshot; include appearance/source in every existing history operation. Start a new generation for capture, image open, clipboard open, and Show Last Screenshot. Route Background, Aspect Ratio, Device Frame, Fine Tune, Reset Appearance, and preset application through document operations; use slider editing callbacks to coalesce gestures and finish an outstanding gesture before another command. Persist working appearance/source through the callback, suppressing writes in preview mode as today. Initial load must neither add Undo nor rewrite the old appearance data.
- [ ] **Step 4 — Verify.** Run Step 2 and the existing `swift test`; expect pass. Build with `swift build`; verify existing rendering tests still exercise full-resolution composition. Manually check a fresh screenshot retains current styling and still starts with Solid Arrow.
- [ ] **Step 5 — Commit.** Commit this task's files with `feat: include screenshot appearance in editor undo history`.

## Task 3: Preset management and guarded library Undo

**Files:** Create `AppearancePresetController.swift`, `Tests/FreeshotsAppTests/AppearancePresetControllerTests.swift`; modify `App.swift`.

**Interfaces:**
- `@MainActor @Observable final class AppearancePresetController.init(store: any AppearancePresetStoring, document: MarkupDocument)`.
- Read-only `presets: [AppearancePreset]`, `activePresetID: UUID?`, `canUpdateSource: Bool`, `canUndoLibraryChange: Bool`, and `loadError: String?`; `activePresetID` compares the source UUID and full current appearance, never name or another preset with equal values.
- Methods: `load()`, `save(name: String) throws`, `apply(id: UUID)`, `update(id: UUID) throws`, `rename(id: UUID, name: String) throws`, `delete(id: UUID) throws`, `undoLibraryChange() throws`.
- `apply` uses Task 2's `setAppearance`, while source association reconciliation after a library mutation uses `setSourcePresetWithoutHistory`. `update` accepts only the current source and refuses unchanged values. Never mutate a preset as a side effect of manual styling.

- [ ] **Step 1 — Add failing checks.** `applyDoesNotMutateLibrary()` asserts identical preset values after apply, preserved marks/crop/tool, and one screenshot Undo step. `activePresetUsesIdentityAndValues()` covers same-value different UUIDs, renamed source, modified source, reverting to source values, and Reset clearing the source. `libraryWritesBeforePublishing()` injects failures for save/update/rename/delete/Undo and asserts no false success or partial library changes. `deleteUndoCannotStealAnotherImage()` deletes the source, calls document.reset(), then Undo and expects restored definition/order but unchanged new-generation source/appearance. `deleteUndoRestoresUnchangedSource()` expects source restoration when context is unchanged. `updateUndoLeavesWorkingAppearance()` restores only the saved definition and makes the current appearance Custom when appropriate.
- [ ] **Step 2 — Confirm failure.** Run `swift test --filter 'applyDoesNotMutateLibrary|activePresetUsesIdentityAndValues|libraryWritesBeforePublishing|deleteUndoCannotStealAnotherImage|deleteUndoRestoresUnchangedSource|updateUndoLeavesWorkingAppearance'`; expect missing-controller failures.
- [ ] **Step 3 — Implement the controller.** Stage and persist the proposed payload before publishing mutations. Keep one prior-library snapshot for update/rename/delete; a later successful library mutation, including save, replaces or clears it. Deletion records post-deletion source, appearance revision and image generation; library Undo restores source only while that context is unchanged. Applying/changing screenshot styling is not a library mutation and must not clear library Undo. Preserve order and UUIDs; expose the approved exact validation/storage errors to views.
- [ ] **Step 4 — Verify.** Run Step 2 and `swift test`; expect pass. Confirm controller state survives reinitialization with the same temporary store while generation/history start fresh; no image data is written.
- [ ] **Step 5 — Commit.** Commit with `feat: manage named appearance presets with undo`.

## Task 4: Presets popover, naming sheets, menus and review

**Files:** Create `AppearancePresetsView.swift`, `EditorMenuCommands.swift`; modify `ContentView.swift`, `App.swift`, `docs/STORIES.md`, `docs/DESIGN.md`, `ARCHITECTURE.md`.

**Interfaces:**
- `AppearancePresetsView(controller: AppearancePresetController, hasImage: Bool, onRequestName: (PresetNamingRequest) -> Void)` and `PresetNamingRequest` cases `.save`, `.rename(UUID)`.
- `EditorMenuCommands` receives the coordinator; it triggers the same app-owned presentation state as the toolbar. State names: `presetsPresented: Bool`, `presetNamingRequest: PresetNamingRequest?`. Keep sheet presentation outside the popover and close the popover before setting the sheet request.
- Extend the existing `FREESHOTS_PREVIEW_EDITOR=1` path with `FREESHOTS_PREVIEW_PAGE` values `presets-empty`, `presets-list`, `presets-save`, `presets-name-error`, `presets-update`, `presets-rename`, `presets-delete`. Use in-memory fixtures, generic artwork, and a temporary preference suite. Existing `FREESHOTS_PREVIEW_DARK=1` and `FREESHOTS_PREVIEW_SNAPSHOT` remain the appearance/output inputs.

- [ ] **Step 1 — Implement the approved surfaces.** Add the Presets button before Background, click/keyboard opening only, matching tooltip/accessibility labels, and approximately 300 pt content width. Include generic previews, source-targeted footer actions, per-row context menus, checkmarks, full-name tooltips and an inline library Undo/error row. Support empty/load-error/disabled/long-list states. Save/rename sheets focus their sole field, retain input on error, use exact strings from the spec, and return focus to Presets. Disable save/apply/update without a real image; keep rename/delete available. Add Format menu commands without preset-specific global keys.
- [ ] **Step 2 — Build and capture the actual surfaces.** Run `swift test`, `swift build`, and `./build.sh --debug` (create `build/` first if absent). Expect exit 0 and `build/Freeshots.app`. Use the preview inputs above to capture S-022–S-026 surfaces in Light and Dark into `build/review/presets/`; inspect each PNG locally, not just its existence. Confirm active window chrome and no writes to normal user presets/preferences. Do not install the app.
- [ ] **Step 3 — Exercise interaction checks.** In the locally built app, complete save/apply/update/rename/delete/Undo by keyboard and with VoiceOver. Check hover is unnecessary, cancellation keeps the image, long Unicode names validate at 60 Characters, context menus do not apply styles, native scrollbars appear only when needed, and Increase Contrast/Reduce Transparency/Reduce Motion remain usable. Verify Copy/Save/drag output still matches appearance after preset and Undo changes. Record actual outcomes; pending manual checks remain pending rather than marked passed.
- [ ] **Step 4 — Finish this subsystem.** Update S-022–S-026 only for completed checks, add the Presets entry to the design command map, and document new module ownership in ARCHITECTURE.md. Run `git diff --check`; expect no output. Commit with `feat: add appearance preset controls to screenshot editor`.

## Self-Review and Handoff

Coverage: values/persistence/errors -> Task 1; chronological history and gesture coalescing -> Task 2; explicit management and guarded library Undo -> Task 3; all entry points, naming/empty/disabled states, accessibility and visual checks -> Task 4. Tasks 1–3 publish the exact interfaces consumed by Task 4. Existing copy/save/drag rendering remains shared.

This plan does not implement recapture, add remote services, or authorize an installation. Review this plan before execution; choose native execution or per-task subagents at handoff. Native execution is recommended because controller, document history, bindings, and menu presentation share closely connected interfaces across only four tasks.
