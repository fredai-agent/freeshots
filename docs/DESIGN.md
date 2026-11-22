# Freeshots design plan

## Archetype

Menu bar extra with capture overlays, a floating screenshot editor, and a Settings window. There is no persistent screenshot library or navigation sidebar; the editor uses a compact toolbar with visual Background and Aspect Ratio popovers, a Device Frame menu, and a Fine Tune popover.

## Information architecture

- **Menu bar:** Open Image, Capture Area, Capture Window, Capture Display, Show Last Screenshot when available, Settings, Quit.
- **Capture overlay:** choose or confirm the screen content to capture; Escape cancels.
- **Floating Editor:** full-width screenshot canvas beneath a compact toolbar. Markup, history, and color lead; Background, Aspect Ratio, Device Frame, and Fine Tune follow Undo/Redo behind a separator; Copy, Save, and drag stay at the trailing end. Background and Aspect Ratio open visual previews, and Fine Tune opens an anchored popover.
- **Settings:** General (Capture, Editor, and Startup preferences), Appearance, Keyboard Shortcuts, and Permissions, each in its own native Settings tab. The selected tab is remembered.

## Command map

| Action | Entry point | Shortcut |
|---|---|---|
| Capture Area | Menu bar and app menu | User-configurable |
| Capture Window | Menu bar and app menu | User-configurable |
| Capture Display | Menu bar and app menu | User-configurable |
| Recapture Area / Window / Screen | Menu bar and File menu | Control-Option-Command-4 / 5 / 6, configurable |
| Appearance Presets | Floating Editor and Format menu | Menu/keyboard navigation |
| Save Appearance Preset | Presets popover and Format menu | Menu/keyboard navigation |
| Copy screenshot | Floating Editor, Edit menu | Command-C |
| Save screenshot | Floating Editor, File menu | Command-S |
| Undo / Redo markup | Floating Editor, Edit menu | Command-Z / Shift-Command-Z |
| Close editor | Floating Editor, Window menu | Command-W |
| Settings | Menu bar/app menu | Command-comma |
| Quit | Menu bar/app menu | Command-Q |

The editor uses a compact top toolbar above a full-width screenshot canvas. It groups markup tools, color, and Undo/Redo, then icon-only styling actions with visual popovers for Background and Aspect Ratio, a Device Frame menu, and Fine Tune controls. Fine Tune settings appear in a native popover only while needed. The image remains the visual center without a permanent side panel. Copy, Save, and Drag to Save use the same renderer as the editor composition.

Markup tool shortcuts appear in toolbar tooltips and work throughout the editor.

## Empty states

- Capture is initiated from the menu bar; no empty editor opens at launch.
- If the editor is opened without a screenshot during development, show “No Screenshot” with the first action: “Choose a capture mode from the menu bar.”
- Permission errors appear in the capture overlay with a direct explanation and the macOS Settings action needed to continue.

## Feeling

Instant and focused. The screenshot stays central; frequent tools sit in one predictable toolbar, while occasional styling controls stay one click away. The app keeps familiar Mac shortcuts, menus, save panels, and drag-and-drop behavior.

## Presets and recapture

Presets opens explicitly from the styling toolbar. Each preset stores only screenshot appearance values; applying it is one chronological screenshot Undo/Redo step. Saved definitions change only through explicit update, rename, and delete actions, with a separate library Undo. Naming uses a sheet after the popover closes.

Recapture actions are independent and disabled until a matching successful capture in the current session. Targets are not stored on disk. Area/window selection records authoritative geometry/identity, and ScreenCaptureKit returns fresh pixels. Missing targets never fall back to another region, window, or display. Capture failure/cancellation leaves the previous editor image and edits intact.

## Area selection

Ordinary drag captures immediately on mouse release. Hold Shift through mouse release to keep an adjustable rectangle, then move/resize without holding Shift and confirm with Return or Capture. Resizing handles and Capture appear only in this optional adjustment mode or when selecting by keyboard. Escape cancels either path. Timed capture starts its existing countdown after selection finishes; both paths record the exact area for recapture.

The selection boundary uses one thin white outline with a soft shadow over the dimmed desktop. Keep it visually light in both ordinary dragging and optional adjustment.
