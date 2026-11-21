# Session Recapture Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add independent Recapture Area, Recapture Window, and Recapture Screen commands and configurable global shortcuts, remembering targets only since app launch.

**Architecture:** Use pure core target/geometry values and an in-memory session registry, with authoritative area/window selectors and ScreenCaptureKit capture adapters in the app. CaptureCoordinator serializes commands and accepts the image and matching target together only on success. Preserve original capture bindings while adding separately identified recapture actions. This subsystem can ship independently; if presets ship first, reuse their app test target and shared menu file.

**Tech Stack:** Swift 6.2, AppKit/SwiftUI, ScreenCaptureKit/CoreGraphics, Carbon RegisterEventHotKey, Observation, Swift Testing; no dependencies.

**Spec:** [Approved design](../specs/2026-11-21-presets-and-recapture-design.md); stories S-027–S-030 and preserved S-003/S-018 criteria in [STORIES.md](../../STORIES.md).

## Global Constraints

- “Use macOS 26+, the existing Screen Recording permission, and local storage. Add no network requests, accounts, uploads, sync, or telemetry.”
- “Recapture means obtaining fresh pixels. It never reopens the previous image or silently switches to another target.”
- “Targets exist only for the current Freeshots session. A matching successful capture since launch is required to enable each command. There is no time-based expiry within a session.”
- “Do not add a screenshot library, preset exchange, preset-specific shortcuts, timed recapture variants, automatic periodic capture, or annotation templates.”
- Names are exactly Recapture Area, Recapture Window, Recapture Screen; retain the existing Capture Display label. Defaults are Control-Option-Command-4, -5, -6.
- Original shortcut IDs 1/2/3 and preference keys area/window/display remain unchanged. New action IDs are 4/5/6 and keys recaptureArea/recaptureWindow/recaptureScreen.
- No Accessibility or Input Monitoring permission. Use public capture APIs, not undocumented screenshot metadata or pointer-timing inference.
- Execute only after plan review. Apply repository BAMA Swift, OS integration, UX/layout, testing, and build guidance during implementation. Use `build/Freeshots.app` for verification; do not use `--install` or replace an installed app.

## Review Focus

- A target disappearing after menu validation must preserve the current screenshot and report the race, while a recovered target must work on the next shortcut; Task 5 injects both transitions.
- Negative display origins, nonzero desktop origins, mixed 1×/2× displays, rotation, and transparent gaps must use the same raster rule for initial capture and repeat; Tasks 1–3 cover numerical and real-display cases.
- A same-title replacement window or reused PID/window ID must not silently become the target; Tasks 1, 2 and 4 verify identity and stop for design review if public APIs cannot meet the guarantee.
- Existing user shortcuts can occupy every new default, and macOS can reject both new registration and rollback; Task 6 uses an injected registrar and persistent unassigned states.
- Cancellation or a late completion from another capture must not clear edits, overwrite a target, or show selector pixels; Tasks 3–5 check cancellation, serialization and overlay lifetime.

## File Map

| File | Responsibility |
|---|---|
| Create `tools/recapture_probe.swift` | Local feasibility probe; not part of the shipping app |
| Create `docs/research/recapture-feasibility.md` | Evidence, observed constraints and precise pass/fail outcomes |
| Create `Sources/FreeshotsCore/CaptureTarget.swift` | Modes/actions, immutable identity/geometry and session registry |
| Create `Sources/FreeshotsCore/AreaRasterLayout.swift` | Desktop-point conversion and uniform-scale output/slices |
| Create `Sources/Freeshots/CaptureRequest.swift` | Typed app capture requests/results and test seam |
| Create `Sources/Freeshots/AreaCaptureSelector.swift` | Adjustable, accessible region selection with known geometry |
| Create `Sources/Freeshots/WindowCaptureSelector.swift` | Eligible-window highlight, identity, pointer/keyboard selection |
| Create `Sources/Freeshots/ScreenCaptureService+Area.swift` | Explicit region raster capture and display composition if needed |
| Create `Sources/Freeshots/ScreenCaptureService+Window.swift` | Same-window lookup/availability and capture |
| Create `Sources/Freeshots/ShortcutConfiguration.swift` | Testable migration and transactional registration policy |
| Modify `Sources/Freeshots/ScreenCaptureService.swift` | Public-API request dispatcher and screen capture/availability |
| Modify `Sources/Freeshots/App.swift` | Session coordinator, menus and preview fixtures; remove moved CaptureMode |
| Modify `Sources/Freeshots/Hotkeys.swift`, `SettingsView.swift` | Six actions, optional bindings, settings rows and Carbon adapter |
| Modify/create `Sources/Freeshots/EditorMenuCommands.swift` | Application File menu commands shared with status-menu dispatcher |
| Modify `Package.swift` if needed | Reuse/add FreeshotsAppTests; no framework or dependency additions |

## Task 1: Prove target identity and capture geometry

**Files:** Create `tools/recapture_probe.swift`, `docs/research/recapture-feasibility.md`.

**Interfaces:** A standalone probe with commands `--help`, `--list`, `--rect x,y,width,height --output <local-directory>`, and `--window <id> --output <local-directory>`. It uses ScreenCaptureKit/CoreGraphics only and writes images only for explicit capture commands. Keep the shipping capture path unchanged during this task.

- [ ] **Step 1 — Implement the local probe.** List display UUIDs/current IDs/bounds/scales/rotation and eligible window IDs/owning process launch identities. Capture one rectangle/window, excluding the cursor, with explicit output dimensions. Add a controllable local test-window mode to check close/recreate, overlap, minimize, resizing and app restart; no input-monitoring event taps or Accessibility calls.
- [ ] **Step 2 — Compile and verify the probe boundary.** Run `swift tools/recapture_probe.swift --help`; expect exit 0 with usage and no capture or permission request. Run `swift tools/recapture_probe.swift --list`; expect structured local target metadata or a specific Screen Recording permission error, not an empty apparent success.
- [ ] **Step 3 — Measure actual capture behavior.** With permission, test primary/secondary displays, negative origins, a mixed-scale spanning region, a rotated display if available, display gaps, an overlapped window, shadow on/off, minimized/off-Space state, disappearance and owner restart. Compare the native path with the approved maximum-participating-scale contract; verify whether a single screenshot call suffices or per-display composition is required. Probe known overlay and cursor pixels and inspect the resulting local PNGs. Hardware/Space cases not available remain explicitly unverified.
- [ ] **Step 4 — Record the result and decision.** In recapture-feasibility.md, record API signatures, coordinate origin, actual pixel sizes, visibility/identity limitations and whether every required guarantee is feasible. Public APIs that cannot distinguish a required window identity/availability case are a design issue: stop recapture implementation and present that concrete limitation before replacing selectors. Missing hardware coverage remains a pending release check; never claim a measured result without running it.
- [ ] **Step 5 — Commit.** Commit only the probe and evidence with `chore: verify local recapture APIs and coordinates`.

## Task 2: Target contracts, independent session state and raster layout

**Files:** Create `CaptureTarget.swift`, `AreaRasterLayout.swift`, `CaptureRequest.swift`, `Tests/FreeshotsCoreTests/RecaptureSessionTests.swift`, `Tests/FreeshotsCoreTests/AreaRasterLayoutTests.swift`; move CaptureMode from `App.swift`; add FreeshotsCore imports where needed. Add the app test target in Package.swift only if absent.

**Interfaces:**
- Move the existing `CaptureMode` cases/titles unchanged into FreeshotsCore with public access and Sendable conformance. Add `CaptureAction: String, CaseIterable, Codable, Sendable` cases `captureArea`, `captureWindow`, `captureDisplay`, `recaptureArea`, `recaptureWindow`, `recaptureScreen`; computed `mode: CaptureMode`, `isRecapture: Bool`, `identifier: UInt32`, `storageKey: String`, `title: String` with IDs/keys from Global Constraints.
- `DisplayCaptureSnapshot: Equatable, Sendable` fields `uuid: String`, `bounds: CGRect`, `scale: CGFloat`, `rotation: Double`.
- `AreaCaptureTarget: Equatable, Sendable` fields `rect: CGRect`, `displays: [DisplayCaptureSnapshot]`; `WindowCaptureTarget: Equatable, Sendable` fields `windowID: UInt32`, `ownerPID: Int32`, `ownerLaunchDate: Date`; `CaptureTarget: Equatable, Sendable` cases `.area(AreaCaptureTarget)`, `.window(WindowCaptureTarget)`, `.screen(displayUUID: String)` and computed `mode`.
- Add public memberwise initializers for the three target/snapshot structs. Pure validation seams: `AreaCaptureTarget.isAvailable(in displays: [DisplayCaptureSnapshot]) -> Bool`, `DisplayCaptureSnapshot.find(uuid: String, in displays: [DisplayCaptureSnapshot]) -> DisplayCaptureSnapshot?`, and `WindowCaptureTarget.matches(windowID: UInt32, ownerPID: Int32, ownerLaunchDate: Date) -> Bool`.
- `RecaptureSession.init()`, mutating `recordSuccess(_ target: CaptureTarget)`, `target(for mode: CaptureMode) -> CaptureTarget?`; no Codable conformance or persistence dependency.
- `AreaRasterLayout.init(rect: CGRect, displays: [DisplayCaptureSnapshot]) throws`, read-only `scale: CGFloat`, `pixelBounds: CGRect`, `slices: [AreaRasterSlice]`. Each slice contains `displayUUID`, display-local `sourceRect` in points and output-local `destinationRect` in pixels. Document desktop coordinates as CoreGraphics top-left coordinates and convert AppKit at the selector boundary.
- App: `@MainActor enum CaptureSource { case selection(CaptureMode, displayUUID: String?); case target(CaptureTarget) }`; `@MainActor struct CaptureRequest` fields `source: CaptureSource`, `includeWindowShadow: Bool`, `delaySeconds: Int`; `@MainActor struct CaptureResult` fields `image: NSImage`, `name: String`, `target: CaptureTarget`.
- App: `RecaptureAvailability` cases `.ready`, `.unavailable`; `@MainActor protocol ScreenCapturing { func capture(_ request: CaptureRequest) async throws -> CaptureResult?; func availability(of target: CaptureTarget) async throws -> RecaptureAvailability }`. Cancellation returns nil; permission/capture failures throw. Existing legacy API remains until Task 5 switches production callers.

- [ ] **Step 1 — Add failing checks.** `targetsAreIndependentAndSessionOnly()` records area, window and screen targets, asserts all retained independently, then asserts a new RecaptureSession has none. `targetIdentityIgnoresDisplayOrderAndPointer()` resolves UUIDs after list reorder and refuses different UUIDs. `areaConfigurationMustMatch()` accepts only identical participating identity/bounds/scale/rotation. `mixedScaleRasterDimensions()` uses two 100×100 displays at x=0 and x=100 with scales 1 and 2; region (50,10,100,30) must produce scale 2 and 200×60 pixels with two 100×60 destinations. `rasterHandlesNegativeOriginsAndGaps()` asserts translated source/destination coordinates, transparent uncovered pixels, and outward fractional pixel rounding. `actionIdentifiersStayCompatible()` asserts IDs 1–6 and legacy keys exactly.

```swift
let displays = [
    DisplayCaptureSnapshot(uuid: "left", bounds: CGRect(x: 0, y: 0, width: 100, height: 100), scale: 1, rotation: 0),
    DisplayCaptureSnapshot(uuid: "right", bounds: CGRect(x: 100, y: 0, width: 100, height: 100), scale: 2, rotation: 0)
]
let layout = try AreaRasterLayout(rect: CGRect(x: 50, y: 10, width: 100, height: 30), displays: displays)
#expect(layout.scale == 2)
#expect(layout.pixelBounds.size == CGSize(width: 200, height: 60))
#expect(layout.slices.map(\.destinationRect.size) == Array(repeating: CGSize(width: 100, height: 60), count: 2))
```
- [ ] **Step 2 — Confirm failure.** Run `swift test --filter 'targetsAreIndependentAndSessionOnly|targetIdentityIgnoresDisplayOrderAndPointer|areaConfigurationMustMatch|mixedScaleRasterDimensions|rasterHandlesNegativeOriginsAndGaps|actionIdentifiersStayCompatible'`; expect missing-type failures.
- [ ] **Step 3 — Implement the exact contracts.** Separate capture modes from six actions. Derive raster slices by intersecting the region with each display, using the largest intersecting scale, outward global pixel rounding once and local offsets from that raster origin. Only successful capture results call recordSuccess; no opening-image path gains that call. Validate target geometry from explicit current display snapshots, never list position.
- [ ] **Step 4 — Verify.** Repeat Step 2 and run `swift build`; expect pass without changing the current user capture flow. Include a fixture with one missing participating display and one with the same window ID but a different owner launch date; both must be unavailable.
- [ ] **Step 5 — Commit.** Commit this task's files with `feat: model independent session recapture targets`.

## Task 3: Authoritative area selection and raster capture

**Files:** Create `AreaCaptureSelector.swift`, `ScreenCaptureService+Area.swift`, `Tests/FreeshotsAppTests/AreaCaptureTests.swift`; modify `ScreenCaptureService.swift`, `CaptureRequest.swift` if needed for shared protocol declarations.

**Interfaces:**
- `@MainActor protocol AreaCaptureSelecting { func select() async -> AreaCaptureTarget? }`; `AreaCaptureSelector` conforms using local events delivered to its own overlay windows, not global event taps.
- `ScreenCaptureService.captureArea(_ target: AreaCaptureTarget) async throws -> NSImage`; `currentDisplaySnapshots() -> [DisplayCaptureSnapshot]`. Implement Task 2's request path for area while leaving original callers on the legacy method until Task 5.
- Backend capture gets known selected geometry and fresh display snapshots. Reuse the same captureArea path for selected and remembered targets. Injectable screenshot adapters for tests must accept explicit source/destination rectangles and emit local test pixels.

- [ ] **Step 1 — Add failing checks.** `areaCancellationReturnsNoResult()` asserts Escape, close, and task cancellation return nil and release every overlay/continuation once. `selectorCoordinatesMatchRasterLayout()` feeds AppKit points on a negative-origin display and asserts the expected CoreGraphics rect. `areaCaptureExcludesOverlays()` uses a distinct overlay color above synthetic source artwork and asserts it is absent from output; retain a real-desktop manual counterpart. `areaCaptureRevalidatesGeometry()` changes the display snapshot before capture and expects failure without clipping or rerouting.
- [ ] **Step 2 — Confirm failure.** Run `swift test --filter 'areaCancellationReturnsNoResult|selectorCoordinatesMatchRasterLayout|areaCaptureExcludesOverlays|areaCaptureRevalidatesGeometry'`; expect missing-selector/backend failures.
- [ ] **Step 3 — Implement selection and area capture.** Use one coherent desktop selection across display overlays, draggable interior, resize handles, pixel dimensions from AreaRasterLayout, Return confirmation and Escape cancellation. Arrow keys move one point, Shift moves ten; Option-arrow resizes the corresponding edge, with Shift multiplying the step. Expose bounds and actions to VoiceOver. Dismiss overlays and wait for their removal before capture; exclude Freeshots windows where supported. Use the Task 1-established single-call path or compose per-display native-resolution images into the approved raster, leaving gaps transparent.
- [ ] **Step 4 — Verify.** Repeat Step 2; run `swift build`. In a development-only selection path, check all S-003 area interactions and mixed-display dimensions against Task 1 evidence. Record missing hardware coverage; do not replace the working area capture command yet.
- [ ] **Step 5 — Commit.** Commit with `feat: capture known screen regions with editable selection`.

## Task 4: Authoritative window selection and same-window capture

**Files:** Create `WindowCaptureSelector.swift`, `ScreenCaptureService+Window.swift`, `Tests/FreeshotsAppTests/WindowCaptureTests.swift`; modify `ScreenCaptureService.swift`.

**Interfaces:**
- `@MainActor protocol WindowCaptureSelecting { func select() async throws -> WindowCaptureTarget? }`; `WindowCaptureSelector` conforms.
- `ScreenCaptureService.captureWindow(_ target: WindowCaptureTarget, includeWindowShadow: Bool) async throws -> NSImage`; `availability(of:)` uses fresh windows, owning process identity and display metadata from Task 1. Full-screen capture resolves UUID to its current bounds, never a stored display index.
- After this task, ScreenCaptureService fully conforms to `ScreenCapturing` for area/window/screen selections and explicit targets; legacy API still available until Task 5.

- [ ] **Step 1 — Add failing checks.** `windowIdentityRejectsReplacement()` uses a same-title new ID and same ID with different process/launch identity; neither matches. Exercise same-process ID reuse using Task 1 findings; do not invent unsupported lifecycle evidence. `windowCaptureFollowsCurrentBounds()` moves/resizes the same eligible identity and asserts new dimensions. `temporaryWindowUnavailabilityRetainsIdentity()` changes visible -> minimized/off-Space -> visible without substituting another window. `windowShadowUsesCurrentPreference()` verifies the supplied current value, not the old capture's setting. `screenTargetResolvesCurrentDimensions()` reorders/resizes displays and asserts capture of the stored UUID at its current native size.
- [ ] **Step 2 — Confirm failure.** Run `swift test --filter 'windowIdentityRejectsReplacement|windowCaptureFollowsCurrentBounds|temporaryWindowUnavailabilityRetainsIdentity|windowShadowUsesCurrentPreference|screenTargetResolvesCurrentDimensions'`; expect missing behavior.
- [ ] **Step 3 — Implement selection, lookup and capture.** Highlight one eligible window, exclude Freeshots/desktop/overlay surfaces, support pointer click plus Tab/Shift-Tab target cycling, Return confirmation and Escape cancellation. Obtain identity from the actual highlighted candidate, including owner launch identity; take screenshot naming from that selected window. Requery before capture, use its current window filter/bounds, honor Include Window Shadow, and never raise/unminimize or switch Spaces. Use Task 1's verified public APIs and return unavailable if required identity is unknown.
- [ ] **Step 4 — Verify.** Repeat Step 2 and `swift build`. Manually verify overlapping windows, keyboard/VoiceOver selection, close/recreate, movement, resizing, minimize, other Spaces, shadow toggle, screen disconnect/reconnect, and no cursor/overlay pixels. Keep the legacy production path until Task 5.
- [ ] **Step 5 — Commit.** Commit with `feat: select and recapture identified windows and displays`.

## Task 5: Recapture coordinator and session-aware menus

**Files:** Modify `App.swift`, `ScreenCaptureService.swift`, `ContentView.swift`; create/modify `EditorMenuCommands.swift`; create `Tests/FreeshotsAppTests/RecaptureCoordinatorTests.swift`.

**Interfaces:**
- `CaptureCoordinator.perform(_ action: CaptureAction, timed: Bool = false)` is the common menu/hotkey dispatcher; retain a thin `capture(_ mode:timed:completion:)` wrapper only if existing callers need transition compatibility, then remove it when unused.
- Read-only `isCapturing: Bool`, `recaptureSession: RecaptureSession`, `recaptureAvailability: [CaptureMode: RecaptureAvailability]`; `refreshRecaptureAvailability() async` refreshes menu state. Global invocations always validate afresh, including previously unavailable targets.
- Introduce an internal test initializer accepting `any ScreenCapturing`, an async discard-confirmation closure, and editor hide/show hooks. Keep `shared` production initialization. No image or target is published before success.
- `EditorMenuCommands` adds File recapture actions; the status menu gets a separate three-row group immediately after ordinary capture. Both call perform and show the same availability. Preserve preset Format commands if present.

- [ ] **Step 1 — Add failing checks.** `failedCapturePreservesEditorAndTargets()` injects permission failure, generic failure and nil cancellation; assert image/name/crop/marks/history and all targets unchanged, editor visibility restored. `discardCancellationDoesNotHideEditor()` asserts no backend call. `onlySuccessfulMatchingCaptureChangesTarget()` covers ordinary/timed success and all image-opening/reopening paths. `lateAndDuplicateCaptureCannotOverwrite()` holds one request, invokes another, then completes the first; assert one accepted result/target and one editor reset. `revalidationHandlesLossAndRecovery()` distinguishes known-unavailable no-op, newly disappeared target status, and recovered target success. `timedCaptureUsesOneFiveSecondDelay()` asserts the coordinator sends exactly one request with delaySeconds=5 for timed selection and delaySeconds=0 for recapture. In service tests, inject selection/countdown/image-capture hooks and assert selection -> countdown -> fresh image order, plus cancellation at selection and countdown.
- [ ] **Step 2 — Confirm failure.** Run `swift test --filter 'failedCapturePreservesEditorAndTargets|discardCancellationDoesNotHideEditor|onlySuccessfulMatchingCaptureChangesTarget|lateAndDuplicateCaptureCannotOverwrite|revalidationHandlesLossAndRecovery|timedCaptureUsesOneFiveSecondDelay'`; expect missing dispatch/state seams.
- [ ] **Step 3 — Switch production orchestration.** Serialize operations and reject concurrent selection/countdown/capture activations. Capture explicit display UUID at command invocation for ordinary screen capture. Commit result image, name and matching session target together; reset crop/marks/history and select Solid Arrow while retaining current appearance. Preserve the existing Remember Last Screenshot behavior independently. Replace native area/window subprocess selection only now that Task 1–4 checks pass; keep display-only implementation if it already meets the typed contract. Remove obsolete mouse-up countdown inference and native timed area/window delay; the existing countdown overlay follows confirmed selection exactly once.
- [ ] **Step 4 — Add availability and errors.** Refresh on menu opening, display changes and application termination; revalidate every execution. Known-still-unavailable shortcuts do nothing, newly lost targets show the exact spec status messages, and recovered targets capture. Capture/permission errors retain old pixels/edits and restore editor visibility; without an existing image, show the existing error editor without a fake successful image. Target registry never enters UserDefaults or Application Support. Add preview pages `recapture-empty`, `recapture-ready`, `recapture-unavailable` under the existing isolated preview path.
- [ ] **Step 5 — Verify and commit.** Run Step 2, `swift test`, and `swift build`; expect pass. Manually check all three menu commands, five-second capture and cancellation, restart disabling, and no reset of unrelated targets. Commit with `feat: add independent session recapture commands`.

## Task 6: Independent shortcuts, migration and complete review

**Files:** Create `ShortcutConfiguration.swift`, `Tests/FreeshotsAppTests/RecaptureShortcutTests.swift`; modify `Hotkeys.swift`, `SettingsView.swift`, `App.swift`, `EditorMenuCommands.swift`, `docs/STORIES.md`, `docs/DESIGN.md`, `ARCHITECTURE.md`.

**Interfaces:**
- Move `ShortcutBinding` into ShortcutConfiguration.swift, keeping the existing JSON field names `keyCode`, `modifiers`. Add `ShortcutSlot: Codable, Equatable` with `binding: ShortcutBinding?` to represent persistent Not Set.
- `@MainActor protocol ShortcutRegistering { func register(_ binding: ShortcutBinding, for action: CaptureAction) throws; func unregister(_ action: CaptureAction) }`. Carbon adapter stays in Hotkeys.swift.
- `@MainActor final class ShortcutConfiguration.init(defaults: UserDefaults, registrar: any ShortcutRegistering)`; read-only `bindings: [CaptureAction: ShortcutSlot]`, `errors: [CaptureAction: String]`; `loadAndRegister()`, `set(_ binding: ShortcutBinding?, for action: CaptureAction)`, `restoreDefaults()`.
- Preserve the original `captureShortcuts` dictionary of legacy keys/bindings when reading migration input. Persist the new six-slot schema under `captureActionShortcuts.v1`, migrate once, and leave the original data untouched. Existing choices win before attempting new defaults. A null slot is deliberate Not Set, never a signal to restore a default on relaunch.
- HotkeyCenter becomes the observable Carbon adapter/dispatcher, with `onAction: (@MainActor (CaptureAction) -> Void)?`; new settings recorders accept `ShortcutBinding?` and display Not Set without inventing a default. `ShortcutCaptureField` and its NSView use the row's action title for accessibility.

- [ ] **Step 1 — Add failing checks.** `migrationPreservesLegacyBindings()` uses custom area/window/display keys including all three new-default collisions and asserts unchanged originals plus null new slots. `unassignedSurvivesRestart()` reloads a failed new-default registration and asserts no retry. `shortcutAssignmentPreservesPreviousOnConflict()` covers another action and OS rejection. `defaultsCommitAtomically()` injects failure after several registrations and asserts unchanged stored bytes/bindings plus attempted restoration of every previous live registration. `rollbackFailureIsVisible()` rejects a rollback key and asserts inline error while saved assignments remain unchanged. `oneKeypressDispatchesOnce()` delivers the same real keypress through the actual menu/Carbon integration and checks one backend call; pair an adapter unit check with a manual active-editor run.
- [ ] **Step 2 — Confirm failure.** Run `swift test --filter 'migrationPreservesLegacyBindings|unassignedSurvivesRestart|shortcutAssignmentPreservesPreviousOnConflict|defaultsCommitAtomically|rollbackFailureIsVisible|oneKeypressDispatchesOnce'`; expect missing six-action schema/configuration behavior.
- [ ] **Step 3 — Implement migration, registration and settings.** Add the six action rows and exact defaults. Registration failure for a new default stores Not Set; never reassign an existing action. For Restore Defaults, unregister this app's own bindings before attempting the complete default set; commit new preferences only after full registration success, otherwise remove partial new registrations and attempt every old one, reporting rollback refusal. Existing registration errors remain distinct from null choices. Carbon event IDs resolve directly to CaptureAction and route to the same coordinator as menu actions; ensure SwiftUI menu shortcuts do not cause duplicate execution.
- [ ] **Step 4 — Run automated and visual checks.** Run Step 2, `swift test`, `swift build`, and `./build.sh --debug` (create `build/` first if absent); expect pass and `build/Freeshots.app`. Add isolated preview pages `recapture-shortcuts` and `recapture-shortcut-conflict`. Capture and inspect every S-027–S-030 menu/selector/settings/error surface in Light and Dark under `build/review/recapture/`, using the existing preview snapshot inputs. Do not install the app or store real screenshots in fixtures.
- [ ] **Step 5 — Complete acceptance review and commit.** In the locally built app, verify all six global actions from another app and with the editor active, recording conflicts, Escape cancellation, VoiceOver/menu disabled states, recovery on reconnection, and restart reset. Exercise real area/window selectors, five-second countdown and shadow settings after migration. Update S-003/S-018 native-selector implementation notes and S-027–S-030 status only where actual checks pass; keep unavailable hardware checks explicit. Update design command map and architecture boundaries, run `git diff --check`, then commit with `feat: add configurable recapture shortcuts and migration`.

## Self-Review and Handoff

Coverage: capture feasibility -> Task 1; session independence, action identity and raster contract -> Task 2; area selection/capture -> Task 3; window/screen identity and availability -> Task 4; transactional editor replacement, timing, menus and errors -> Task 5; migration/rollback, settings, local and global dispatch and final review -> Task 6. The only production switch to the new selectors is Task 5, after their checks. UI tests must use fresh isolated preferences/stores, while deliberate real-desktop checks keep images in build/review only.

Review this plan before execution. Native execution is recommended because geometry, selectors, capture service, coordinator and shortcut dispatch share interfaces and must be integrated sequentially. If Task 1 reveals a public-API limitation, resolve that specific issue before continuing recapture; the independent presets plan can still ship.
