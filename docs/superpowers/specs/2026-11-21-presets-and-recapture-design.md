# Saved appearance presets and recapture

Date: 2026-11-21
Status: Approved by the user; implementation is on codex/presets-recapture. See [verification and remaining release checks](../../verification/2026-11-21-presets-and-recapture.md).

## Intent and decisions

Make repeated screenshot work faster: switch between named screenshot appearances and take fresh screenshots of previously selected targets.

Confirmed by the user:
- Provide **Recapture Area**, **Recapture Window**, and **Recapture Screen**, each with its own configurable global shortcut.
- Each action remembers its own last successful target independently. A window capture does not replace the remembered area or screen.
- Targets exist only for the current Freeshots session. A matching successful capture since launch is required to enable each command. There is no time-based expiry within a session.

The user accepted the complete proposal, including preset interactions, default shortcuts, target-unavailability rules, and capture-service changes. Applying a preset continues today's behavior: the resulting appearance is used for later captures and opened images, including after relaunch.

## Goals, constraints, and exclusions

- Keep the Floating Editor focused on its screenshot and retain copy, PNG save, and drag-to-file delivery.
- Presets contain styling values only. Recapture targets contain identity and geometry only, in memory.
- Use macOS 26+, the existing Screen Recording permission, and local storage. Add no network requests, accounts, uploads, sync, or telemetry.
- Do not add a screenshot library, preset exchange, preset-specific shortcuts, timed recapture variants, automatic periodic capture, or annotation templates.
- Recapture means obtaining fresh pixels. It never reopens the previous image or silently switches to another target.

## Approaches

### Presets

1. **Dedicated Presets popover — approved.** Add one control at the start of the existing styling group, with saved styles and their management actions together. It makes whole-appearance styles distinct from the Background color choices. Cost: one additional toolbar control.
2. Put presets inside Background or Fine Tune. Avoids an additional toolbar control, but hides a feature that also controls ratio and device frame under an incomplete label.
3. Put preset management in Settings. Keeps the editor smaller, but separates saving and applying a style from the screenshot being styled.

The user accepted option 1 with the complete design proposal.

### Recapture

1. **Three independent session commands — chosen by the user.** Each command repeats its own most recent target and has its own shortcut. Retains all three targets while switching capture modes.
2. One repeat-last-capture command. Fewer controls, but a different capture mode would replace the target and prevent the independent recapture the user requested.
3. A separately configured reusable area. Preserves the existing capture pipeline, but adds setup and does not cover remembered windows and screens.

## Saved appearance presets

### Contents and persistence

An Appearance Preset stores the complete `ScreenshotAppearance`: background, padding, screenshot corners, picture corners, shadow enabled/blur/opacity, device frame, and aspect ratio. It excludes screenshot pixels, crop, marks, markup color/tool, filename, target identity, window-shadow preference, and interface Light/Dark appearance.

Store a versioned local preferences payload containing preset UUID, name, and appearance, plus an optional selected-preset UUID. Reuse the existing `screenshotAppearance` preference for the working appearance; migrate it without changing its values. Presets survive relaunch and are independent of Remember Last Screenshot.

Names are trimmed, contain 1–60 characters, and are unique using case-insensitive comparison. Show inline validation rather than overwriting a matching name. Preserve creation order; renaming and updating do not reorder the list. The builder may choose the exact storage key and sorting implementation.

Do not store screenshot thumbnails. Each row uses a small appearance preview rendered around neutral placeholder artwork, with a checkmark and name for selection.

### Entry points and surface

- **Toolbar:** Presets button, using a stack symbol, before Background. Tooltip: “Choose or save an appearance preset”. VoiceOver label: “Appearance Presets”; value: the active preset name or “Custom”.
- **Application menu:** Format > Appearance Presets opens the same popover; Save Appearance Preset… opens the save sheet. No new global shortcut for presets.
- **Popover:** approximately 300 pt wide, fitting content up to the available screen height. Header “Appearance Presets”; saved rows; Save Appearance Preset…; selected-row actions Update Preset, Rename Preset…, and Delete Preset. Also expose management actions in the row context menu.
- Open the popover by explicit click or keyboard activation. Do not introduce accidental preset application on hover. Existing styling controls retain their current behavior.
- Before opening a save or rename sheet, close the popover. Attach the sheet to the Floating Editor; never nest modals. Return saves or renames; Escape cancels and restores focus to Presets.

Popover content outline (not a pixel layout):

```text
Appearance Presets
  [preview] Documentation       ✓
  [preview] Product Images
  [preview] Plain
────────────────────────────────
Save Appearance Preset…
Update Preset
Rename Preset…
Delete Preset
```

The checked row is the current source preset when its values match. The trailing management actions target that source; a row context menu targets that particular row even when it is not the source. Update appears only on the source row/context menu and always uses the current working appearance. Clicking a preview/name applies its preset; opening a context menu never applies it.

### Interaction and state

1. Style a screenshot with existing controls -> Presets -> Save Appearance Preset… -> enter a name -> Save. The saved preset becomes active; the screenshot appearance does not change.
2. Presets -> choose a row -> apply its complete appearance immediately -> close the popover. Preserve image pixels, crop, marks, and selected markup tool. No separate Apply button or success alert.
3. Changing any appearance control after applying a preset shows “Custom” and removes the row's active checkmark. Retain its source UUID for the explicit Update Preset action; do not modify the saved definition automatically. If the values match the source preset again, show it as active again.
4. Update Preset explicitly replaces that source preset's values with the current appearance. Disable Update when there is no source preset or its values already match. Saving another preset changes the source to that new preset. Reset Appearance clears the source and shows Custom.
5. Rename Preset… changes only its name. Delete Preset removes only its saved definition; the current screenshot and working appearance remain unchanged. Deleting the source clears the source UUID and shows Custom.

Empty: “No saved presets” and “Save this screenshot’s appearance to use it again.” Keep Save Appearance Preset… available when a real image is open. In the blank permission/development editor, disable save, apply, and update; rename/delete can still manage existing definitions.

Long names truncate with a tooltip showing the full name. Selection is indicated by a checkmark and accessibility value, not color alone. The list scrolls only when needed and retains system scrollbars.

Save errors: “Unable to save presets. Try again.” Keep the sheet and typed name for retry. Name errors: “Enter a preset name.”, “Use 60 characters or fewer.”, and “A preset with this name already exists.” Preserve the last committed library if a write fails. If stored data cannot be decoded, retain the original payload, show “Unable to load saved presets.”, and do not overwrite it with an empty list.

Applying a preset is one editor undo step. Extend the shared editor history to include appearance alongside marks and crop, so interleaving preset application, styling changes, and markup has one chronological Undo/Redo order. Coalesce each slider drag into one history step. Undo/Redo restores appearance and its source-preset association without editing saved preset definitions. If the referenced preset no longer exists or matches, show Custom. Existing styling controls must participate in this history to avoid stale appearance restoration.

Preset updates, renames, and deletes offer an inline Undo action in the popover for the latest successful library change, until the next library change or app quit. This library Undo is separate from screenshot Command-Z. Persist the original change before showing success; a failed write must not claim success. Library Undo is also transactional and reports write failures inline.

Undoing deletion restores the source association only if the working appearance, source association, and editor-image generation have not changed since deletion. Otherwise it restores only the definition and list position. Retain a revision token with the library transaction to make that test explicit; undoing a library action must not apply an appearance to another screenshot. Undoing update similarly restores the old definition but leaves current screenshot styling unchanged, which can make the current appearance Custom.

## Recapture

### Menu and shortcuts

Add a group after the existing immediate capture commands:

| Command | Default | Target |
|---|---|---|
| Recapture Area | Control-Option-Command-4 | Last successfully captured area |
| Recapture Window | Control-Option-Command-5 | Last successfully captured window |
| Recapture Screen | Control-Option-Command-6 | Last successfully captured display |

These defaults extend the existing capture shortcuts on 1, 2, and 3 without changing saved bindings. Show the assigned shortcuts in the menu. Add three labeled rows to Settings > Keyboard Shortcuts and apply conflict checking across all six actions. A conflicting assignment preserves the previous working binding. Restore Defaults includes all six actions.

On upgrade, preserve all existing assignments first. If a new recapture default conflicts with an existing binding or cannot register with macOS, leave that new action unassigned, show “Not Set” with the existing inline conflict message, and persist the unassigned state so relaunch does not keep retrying the default. Do not invent another key combination. Restore Defaults commits the saved bindings atomically across all six actions: on any conflict, keep the previous complete saved binding set, mark the conflicting row, and leave preferences unchanged. Temporarily unregister this app's keys before attempting the complete replacement to avoid conflicts with its own old bindings; attempt to restore every previous live registration on failure and report any macOS refusal during rollback inline. Restoring all prior live registrations is best effort because macOS may reject a key that another app has claimed in the meantime. An unassigned action remains available by menu when its target exists.

The recapture group is present from launch, with commands disabled until their targets exist and are available. Keep the user's requested “Recapture Screen” wording; the existing “Capture Display” command retains its current name. Provide the same recapture commands in the application File menu while the editor is open. Global and local shortcuts route through one action dispatcher so a keypress captures once.

### Target lifecycle

Keep independent `lastArea`, `lastWindow`, and `lastScreen` records in memory. They start empty at every launch, regardless of Remember Last Screenshot. A successful ordinary or timed capture updates only the matching record, atomically with accepting the new image. Cancellation, capture failure, Open Image, Open from Clipboard, Show Last Screenshot, crop, and appearance changes do not establish or replace targets. Successful recapture retains the matching target and refreshes any descriptive metadata; it does not overwrite the other two.

Validate availability when opening the menu and immediately before any command executes. React to display changes and application termination while running. Disable recapture while capture/selection/countdown is already in progress; ignore duplicate shortcut activation. Disabled shortcuts have no capture side effects.

| Target | Identity and behavior | Unavailable behavior |
|---|---|---|
| Area | Store the confirmed rectangle in a documented desktop coordinate system, plus identity, bounds, scale, and rotation for each intersecting display. Capture that same rectangle, independently of the current pointer, screenshot crop, or previous markup. Preserve support for regions on any display and spanning displays. | Disable if any participating display is absent or its geometry, scale, or rotation differs. Never clamp the rectangle or move it to another screen. A new successful area capture establishes a new target; restoring the original display configuration can make the old record usable again. |
| Window | Store window ID with owning process identity, including launch identity to guard PID reuse. Recapture that window at its current size, following movement and resizing. Use the current Include Window Shadow preference. Never match by title alone. | Disable if the original window has closed, its process identity changed, or it is minimized or on another Space. Do not unminimize, raise, or switch Spaces. Temporary unavailability retains the record; a replacement window with the same title is not the same target. |
| Screen | Store stable display identity, not screen-list index or pointer position. Resolve its current bounds and native pixel dimensions at capture time. | Disable while that display is disconnected. Reconnecting the same display can restore availability within the session. Resolution changes alone do not invalidate a full-screen target. |

Window capture uses window content even if another window overlaps it, consistent with ordinary window capture. Area and screen recapture capture their current visible screen content. Do not carry redactions or other marks into fresh content.

Raster contract for spanning regions: use a single output scale equal to the largest backing scale among intersecting displays. Output bounds are the stored desktop rectangle rounded outward once to that raster grid; output width and height follow those raster bounds. Capture each display portion at native resolution, upscaling lower-scale portions only as needed; do not downsample higher-scale content. Gaps between displays are transparent. Use the same rule for initial area capture and its recapture. Prefer a single ScreenCaptureKit request if it satisfies this contract; otherwise compose display portions locally. Verify this approved contract against the current native capture output during the feasibility check; mixed-scale output has not yet been tested.

### Execution, errors, and feedback

Command/shortcut -> validate target and permission -> existing unsaved-edit confirmation if needed -> hide Freeshots editor and selection surfaces -> capture fresh content -> open Floating Editor with current appearance, a fresh name, full image bounds, empty markup/history, and Solid Arrow selected. Success is quiet and visible in the new image. The existing Remember Last Screenshot preference controls whether its pixels are saved for reopening; target records themselves are never persisted.

If the user cancels the unsaved-edit confirmation, nothing is hidden or replaced. On capture or permission failure, preserve the previous image, crop, marks, and target records, and restore the editor if it was visible. Use the existing permission guidance. Never create an empty successful capture or silently invoke another capture mode.

If a target disappears between menu validation and execution, disable its action and show the relevant message in the existing editor status area. If there is no editor, use the existing capture-error editor presentation without a fake screenshot:
- Area: “The previous area is unavailable. Use Capture Area to select it again.”
- Window: “The previous window is unavailable. Use Capture Window to select a window.”
- Screen: “The previous screen is unavailable. Reconnect it or use Capture Display.”

Revalidate the retained target on the next menu opening or shortcut invocation so a temporary disappearance is recoverable. Do not continuously take screenshots to check availability.

A shortcut always freshly revalidates its target, including a target previously known to be unavailable. If it has become available again, capture it; if it remains unavailable, the shortcut is a quiet no-op and leaves the editor unchanged. If the action was available but validation or capture discovers that it has just disappeared, report the race-time failure using the messages above. Menu disablement is advisory; execution always revalidates.

## Capture-service implications

The current `ScreenCaptureService` shells out to native interactive `screencapture` and returns only `NSImage`. The current window name is inferred after capture; it is not a reliable target identity. New recapture commands alone cannot recover missing selection geometry or window identity from that result.

Implementation boundary: return a typed capture result with image, screenshot name, and the actual selected target. Keep capture modes separate from actions: three capture modes, six immediate capture/recapture actions. Preserve existing shortcut storage keys and hotkey identifiers for the original three actions.

Use Freeshots-owned area and window selectors to obtain authoritative geometry/identity, then public ScreenCaptureKit screenshot APIs for the selected target. Following the user's interaction correction, ordinary area dragging captures on mouse release. Holding Shift through release keeps an adjustable rectangle; moving/resizing then works without Shift, with Return or Capture confirmation. Keep dimensions, Escape cancellation, and keyboard controls. Adjustment handles and Capture appear only in the optional adjustment/keyboard path. Window selection highlights one eligible window and confirms with a click; Escape cancels. The timed variants use the same confirmed target, then the existing five-second countdown. Window and area selectors must be operable without adding Accessibility or Input Monitoring permission. This selection-implementation change is part of the approved proposal, subject to the feasibility check below.

The installed macOS SDK documents `SCScreenshotManager.captureScreenshot(rect:configuration:completionHandler:)` for desktop rectangles in points across displays, and `captureScreenshot(contentFilter:configuration:completionHandler:)` for filtered content, both available on macOS 26. Use explicit pixel sizing and verify coordinate conversion, Retina/mixed-scale output, cursor exclusion, and window-shadow behavior during implementation. Never infer target identity from mouse-up timing, image dimensions, titles, or undocumented screenshot metadata. No broad migration of unrelated capture or rendering code is required.

A small implementation feasibility check must establish authoritative selection, overlay exclusion, pixel dimensions, and cross-display coordinates before the new selectors replace the existing ones. This check belongs in the implementation plan after design approval; it has not been run as part of this design task.

Include window-ID reuse within the same process, minimized/off-Space detection, and stable display identity in that check. If public APIs cannot meet an identity or availability guarantee without additional permissions, return that limitation to design before implementation rather than silently weakening the guarantee. S-003 and S-018 describe the shipped native-selection path; the planned S-027/S-028 selector work supersedes those implementation-specific UX notes only when implemented, retaining their capture, cancellation, accessibility, and five-second countdown acceptance criteria.

## Accessibility and visual review

- All preset actions support keyboard navigation; the naming sheets focus their sole text field. Return confirms and Escape cancels. Focus returns to the triggering control.
- VoiceOver announces preset names, active/custom state, validation errors, recapture names, disabled state, and capture errors. Generic row previews are decorative.
- Capture selectors preserve the keyboard and VoiceOver acceptance criteria of S-003. Include an accessible selection confirmation path for window selection rather than requiring a pointer click.
- Use existing semantic colors, system typography, focus indicators, and native menu/sheet surfaces. Check Light, Dark, Increase Contrast, Reduce Transparency, and Reduce Motion.
- No nested popovers/sheets, hover-only management actions, decorative motion, or new persistent inspector.

## Validation and delivery

Implementation stories S-022–S-030 in `docs/STORIES.md` define the checks. Snapshot names are target review surfaces, not screenshots already produced.

Unit checks should cover preset round trips and name validation, unchanged definitions after application, interleaved appearance/markup undo, independent session targets, failed/canceled capture transitions, stable display identity, geometry validity, and shortcut migration/conflicts. Manual checks must exercise real target changes, mixed-resolution displays, overlays absent from captures, unsaved edits, permission failure, and restart behavior. Visual review covers all new surfaces in Light and Dark. No tests or app execution are needed to validate this documentation-only change.

Suggested implementation order: presets and their editor history integration; capture target/result contracts and selectors; the three recapture actions; shortcut settings; build and interaction review. The builder chooses exact file boundaries, symbol choice, row metrics, persistence encoding details, and availability-refresh scheduling within these constraints.

## Builder review

An independent builder check identified three choices made explicit in the accepted proposal: conflicting new shortcut defaults remain unassigned and Restore Defaults is atomic; mixed-scale area output uses the largest participating backing scale; deletion Undo restores the source association only if the working context is unchanged. The capture feasibility check remains implementation work, not a completed validation result.

## Implementation plans

The two subsystems have separate plans and can ship independently. Implement presets first, then recapture:
- [Saved appearance presets](../plans/2026-11-21-appearance-presets.md)
- [Session recapture](../plans/2026-11-21-session-recapture.md)
