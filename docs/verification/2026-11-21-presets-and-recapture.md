# Appearance presets and session recapture verification

Date: 2026-11-21. Branch: `main` (feature branch merged).

## Implemented behavior

S-022–S-026: local versioned appearance presets, explicit save/apply/update/rename/delete, neutral previews, source/Custom tracking, transactional library Undo, and chronological screenshot Undo across styling, crop and markup. Existing working appearance persists using its original preference key. No image bytes or thumbnails enter the preset store.

S-027–S-030: independent in-memory area/window/screen targets; new area and window selectors; fresh ScreenCaptureKit screenshots; exact display identity and area geometry checks; window ID plus owner PID/launch-date checks; cancellation/failure preserve the prior editor; six configurable Carbon shortcuts with legacy migration and transactional Restore Defaults. Default recapture keys are Control-Option-Command-4/5/6. Targets never persist across launch.

## Automated evidence

- `swift test`: 61 passing checks (25 core and 36 app), including corrupt/future-version preset storage, write failures, Unicode name validation, editor history, guarded delete Undo, identity changes, mixed-scale/negative-origin/gap raster fixtures, capture orchestration, cancellation, busy suppression, shortcut migration/conflicts/persistence and failed-reset rollback.
- New regression tests were observed failing before their fixes: unavailable display identity safely returns no UUID; selector dimensions use the actual pixel raster.
- Debug and release app builds and code-signature verification run locally; no installation step is used.
- Grid lint passes for the changed feature views. This repository does not have frame-probe instrumentation; no measured-frame audit is claimed.

Raw outputs and images live under ignored `build/review/`; screenshots remain local.

## Live interaction evidence

`tools/check-recapture-runtime.py` uses a separately bundled, signed synthetic source app, isolated preview preferences, and real global keypresses while the source app is foreground. Before the area-interaction correction below, it passed seven accepted captures:

| Action | Pixels | Source |
| --- | --- | --- |
| Capture Window | 800×544 | Blue synthetic window |
| Capture Area | 200×160 | Blue synthetic interior |
| Recapture Window | 800×544 | Same window |
| Recapture Area | 200×160 | Same area |
| Recapture Window | 1000×664 | Same identity, resized and green |
| Recapture Area | 200×160 | Original rectangle, now green |
| Recapture Screen | 5120×2880 | Opaque green synthetic cover |

Exactly one result was accepted per keypress. Area and window targets stayed independent. Selector/editor overlays did not enter captured content. The screen test covered the display with synthetic artwork before invoking capture; no existing desktop screenshot was retained. Test reports store action names, dimensions and one synthetic color sample only.

External Accessibility inspection of actual File menu items verified all three commands disabled at launch/unavailable and enabled in the ready state, with key equivalents 4/5/6 and Control-Option-Command modifiers. Execution always revalidates the real target.

Real keyboard/Accessibility actions exercised preset naming with Return, rename, deletion and inline Undo. Controller tests cover applying/updating and preservation of screenshot state. Toolbar controls retain individual accessibility names.

## Visual review

Light and Dark native window captures cover preset empty/list/save/name-error/update/rename/delete states, six shortcut rows, an assignment conflict with Not Set, and synthetic area/window selection. Sheets are readable, validation stays inline, management controls remain separate from applying a style, and selectors have clear borders and keyboard hints. Native captures were used for review; cached-view images with missing material/text are not visual evidence. Images are under `build/review/presets/`, `recapture-ui/` and `confirmed-ui/`.

## Remaining release checks

- Multiple physical displays, mixed backing scales, rotation, unplug/reconnect, display gaps, and resolution changes. Pure fixtures cover layout/availability rules; this Mac has one display.
- Full VoiceOver spoken navigation and announcements, Increase Contrast, Reduce Transparency, and Reduce Motion. Keyboard paths and Accessibility attributes were checked; those system modes were not toggled.
- Off-Space/minimized window recovery and same-process window-ID reuse are not fully exercised on real OS windows. No title fallback is allowed; see the feasibility report for public identity limits.
- Complete manual export delivery through clipboard, Save and Finder drag after interleaved preset/markup/crop Undo. Rendering/history tests cover the underlying values; those complete delivery flows have not all been repeated.

## Implementation decisions

- Preset UI and capture-target integration shared one buildable commit when CaptureMode moved into the core target. This affects commit organization only.
- The dispatcher is async; UI and Carbon callbacks start Tasks. Tests await the real orchestration interface instead of a test-only wait API.
- Cross-display areas compose per-display native captures at the largest participating scale, with transparent gaps. Capture rejects rasters over 32768 pixels on either axis or 160 million total pixels rather than risking unbounded allocation.
- Window selection excludes Freeshots windows, desktop surfaces and nonzero window layers. Floating utility windows remain outside this implementation’s eligible set. Unknown process launch identities are unavailable.
- Existing shortcut labels support ANSI letters, digits 1–9 and Space. Other recorded keycodes still register through Carbon, but may display as “Key n” and have no native menu equivalent. Improving those labels/layout mapping remains follow-up polish.

## Area interaction correction

The user preferred the original quick capture gesture. Ordinary area dragging now captures on release; hold Shift through release to keep the optional adjustable rectangle, then move/resize without Shift and confirm with Return or Capture. Ordinary dragging shows no resize handles or Capture button. Keyboard selection can still enter adjustment mode. Timed capture and recapture keep using the confirmed target.

Event-driven regression tests exercise the actual NSView mouse handlers: normal release captures immediately; Shift pressed at the start or during dragging retains the selection; later resizing without Shift stays adjustable; releasing Shift before mouse-up captures immediately and uses the final pointer position. The ordinary-release and early-Shift-release tests failed before the implementation and passed afterward. The full suite passes 61 checks.

Native Light/Dark previews of ordinary dragging and optional adjustment were inspected under `build/review/area-drag/`; only adjustment shows handles and Capture. Grid lint passes. Debug and release builds succeed without installation.

The live global-shortcut rerun could not complete: a full-display transparent NotificationCenter window at layer 21 blocked the helper's synthetic-source visibility check; later attempts also failed to reach the selector reliably. No unrelated window was clicked. Temporary changes to that helper's activation logic were reverted. The updated nine-capture harness includes plain release, Shift adjustment and adjusted-area recapture, but a successful run of those new live checks is still pending. The event-driven tests and native previews above are the evidence for this correction; the earlier seven-capture result does not prove the new gesture.
