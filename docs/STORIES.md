# Freeshots stories

## M1 — Screenshot core loop

The user can capture a screenshot, mark it up, and copy, save, or drag it to a local destination. Screens listed here are target snapshot names; no reference screenshots exist yet.

### S-001 Choose a capture mode from the menu bar

As the user, I open the menu bar item and choose Capture Area, Capture Window, or Capture Display.

Screens: 01-menu-bar.png, 02-area-selection.png, 03-window-selection.png

Acceptance:
- [manual] The menu bar item is available while Freeshots is running without opening a main window.
- [manual] Each capture command starts the matching capture flow.
- [manual] Escape cancels capture and returns to the desktop without opening the editor.
- [snap] The menu uses the labels Capture Area, Capture Window, Capture Display, Settings, and Quit.

UX:
- Flow: menu bar item -> Capture Area/Window/Display -> matching capture flow -> Escape cancels or capture opens the Floating Editor.
- Surface: menu bar menu, a few related actions tied to one control.
- States: menu offers the three capture modes, Settings, and Quit; capture starts immediately after a mode is chosen.
- Words: "Capture Area", "Capture Window", "Capture Display", "Settings", "Quit".
- Access: menu actions are keyboard navigable; VoiceOver announces each menu item by the same name.

Status: done

### S-002 Start a capture with a keyboard shortcut

As the user, I press a configured shortcut to start an area, window, or display capture without opening the menu.

Screens: 04-shortcut-settings.png

Depends: S-001

Acceptance:
- [manual] Settings let me assign a separate shortcut to each capture mode.
- [manual] Pressing an assigned shortcut starts its matching capture flow from another app.
- [manual] A shortcut already used by another Freeshots action cannot be assigned twice; the conflict is explained beside the shortcut field.
- [manual] I can restore the original shortcuts.

UX:
- Flow: menu bar item or Command-comma -> Settings -> choose General, Keyboard Shortcuts, or Permissions -> adjust a value or record a shortcut -> close Settings; press a configured shortcut anywhere -> capture flow.
- Surface: native Settings window with topic tabs, the lightest standard navigation for a small set of related preference groups.
- States: the selected tab is remembered; each shortcut shows its current keys; conflicts appear inline with a clear fix; Restore Defaults returns the shipped shortcut set; Permissions shows the current Screen Recording state.
- Words: "Keyboard Shortcuts", "Restore Defaults", "Shortcut already in use".
- Access: tabs and shortcut fields work by keyboard and VoiceOver; Escape cancels shortcut recording.

Status: done

### S-003 Capture a display, window, or area

As the user, I capture the exact screen content I need and continue directly to the Floating Editor.

Screens: 02-area-selection.png, 03-window-selection.png, 05-display-capture.png

Depends: S-001

Acceptance:
- [manual] Display capture records the selected display at its native pixel dimensions.
- [manual] Window capture lets me point to a visible window and select it.
- [manual] Settings includes Include Window Shadow, off by default; when enabled, window captures include the macOS shadow, and when disabled they omit it.
- [manual] Ordinary area capture takes the screenshot when I release the drag, without a separate confirmation step.
- [manual] Holding Shift through the end of the drag keeps the rectangle open for moving/resizing; later adjustments do not require Shift. Return or Capture confirms it.
- [manual] Escape cancels selection; Return confirms an adjustable or keyboard-created area selection.
- [manual] The captured screenshot opens in the Floating Editor without an intermediate save dialog.
- [manual] Capture works on each connected display, including mixed-resolution displays.

UX:
- Flow: menu command or shortcut -> drag an area and release -> Floating Editor; hold Shift while finishing the drag -> adjust the rectangle -> Return or Capture -> Floating Editor. Window selection uses click/Return; Escape cancels. Include Window Shadow in Settings controls window capture appearance.
- Surface: lightweight capture overlay for selection, plus the Include Window Shadow toggle in Settings.
- States: Include Window Shadow is off by default; ordinary area dragging shows bounds and dimensions with no handles or Capture button; Shift-drag exposes adjustment handles and Capture; window selection highlights the target; capture errors explain how to grant Screen Recording access in System Settings.
- Words: "Select an area", "Select a window", "Select a display", "Capture", "Include Window Shadow".
- Access: keyboard can move and resize an area selection; VoiceOver announces selection bounds and confirmation/cancel actions; Include Window Shadow is keyboard accessible; selection is not communicated by color alone.

Status: done

### S-004 Review a screenshot in the Floating Editor

As the user, I see the screenshot immediately after capture so I can decide what to do next.

Screens: 06-floating-editor.png

Depends: S-003

Acceptance:
- [snap] The full screenshot is visible at a useful fit-to-window scale.
- [snap] A compact toolbar spans the editor above the canvas. Markup tools and Undo/Redo are grouped on the leading side; Background, Aspect Ratio, Device Frame, Fine Tune, Copy, Save, and Drag to Save are on the trailing side.
- [manual] Without Screen Recording Permission, the editor shows a blank screenshot and keeps toolbar controls visible; markup tools remain usable, while Copy, Save, and Drag to Save are disabled.
- [manual] A permission message and an Open Settings action appear at the bottom of the editor.
- [manual] Open Settings hides the floating editor so System Settings is visible.
- [manual] Closing the editor discards an unsaved capture after a clear prompt only if edits would otherwise be lost; Escape closes an untouched capture.
- [manual] Reopening the editor is not required to copy or save a capture.

UX:
- Flow: capture completes -> Floating Editor shows the image -> choose a markup tool, use the styling menus or Fine Tune, Copy, Save, drag to save, or close.
- Surface: floating panel kept beside the work, because the user needs to inspect the screenshot and act on it.
- States: capture appears immediately; without Screen Recording Permission, a blank screenshot remains available for markup testing and the permission message appears at the bottom with an Open Settings action that hides the floating editor.
- Words: no capture-mode title; Background, Aspect Ratio, Device Frame, Fine Tune, Copy, Save, and Drag to Save are in the editor toolbar; bottom status "Screen Recording permission required" and action "Open Settings".
- Access: toolbar actions have keyboard shortcuts, tooltips, and VoiceOver labels; Escape closes when no edit is in progress; window can be moved without blocking the screenshot.

Status: done

### S-005 Mark up a screenshot

As the user, I add and adjust arrows, shapes, text, pen strokes, or redactions on the screenshot.

Screens: 07-markup.png

Depends: S-004

Acceptance:
- [manual] I can add, select, move, and remove arrow, shape, text, pen, redaction, and blur marks.
- [manual] The Arrow button selects Solid immediately; hovering reveals a style popover offering Solid, Open, Dashed, and Double, and new arrows use the selected style while existing arrows keep theirs.
- [manual] A fresh screenshot opens with the Solid Arrow tool active; clicking the Arrow icon selects Solid immediately, while hovering reveals the style picker.
- [snap] Solid arrows match the Skitch reference: a lightly tapered tail and compact angular head sized consistently against the screenshot, regardless of drag length.
- [manual] Markup stays editable in the Floating Editor until I close or export the screenshot.
- [manual] Undo and Redo restore the previous markup state.
- [manual] Redacted pixels are permanently covered in copied, saved, and dragged output; the original pixels cannot be recovered from the exported image.
- [snap] Each icon-only markup tool has a tooltip that names the action and its shortcut.

UX:
- Flow: choose Arrow/Shape/Text/Pen/Redact/Blur -> place or draw mark -> select to adjust -> Undo/Redo or continue to Copy/Save/drag.
- Surface: tools in the Floating Editor toolbar; selecting a tool changes how the next canvas gesture behaves.
- States: selected marks show handles; empty text edits can be canceled with Escape; redaction uses a solid opaque fill and is identified by a label as well as color.
- Words: "Arrow", "Shape", "Text", "Pen", "Redact", "Blur", "Undo", "Redo".
- Flow: hover the Arrow button (or open its context menu) and choose an Arrow Style -> draw an arrow -> the selected style remains active for the next arrow.
- Surface: hover popover attached to Arrow, a few related choices tied to one toolbar action; the context menu also exposes every style.
- States: Style choices preview the actual arrow rendering, including filled and open heads and dashed shafts. Solid is the default; the current style is checked in the popover and exposed as Arrow's accessibility value.
- Words: "Solid", "Open", "Dashed", "Double", "Arrow Style".
- Access: every tool has a keyboard shortcut, VoiceOver name, and visible focus state; Escape exits text editing or the active tool before closing the editor.

Status: done

### S-006 Copy a screenshot to the clipboard

As the user, I copy the current screenshot to the clipboard and paste it into another app.

Screens: 06-floating-editor.png

Depends: S-004

Acceptance:
- [manual] Copy places the full-resolution PNG, including current markup, on the clipboard.
- [manual] Copy leaves the Floating Editor open so I can continue editing or save the same capture.
- [manual] Copy completes without displaying a success label; failures remain visible in the editor.
- [manual] Copy uses the same rendered composition as the editor preview, including the selected device frame and its details.
- [manual] Copy works without an internet connection and makes no network request.

UX:
- Flow: select Copy or press its shortcut -> PNG is placed on the clipboard -> editor remains open.
- Surface: icon action in the editor toolbar.
- States: success is quiet; clipboard failure leaves the editor open and explains the retry action.
- Words: "Copy", "Unable to copy screenshot. Try again.".
- Access: Copy has a keyboard shortcut, VoiceOver label, and tooltip.

Status: done

### S-007 Save a screenshot as a file

As the user, I save the current screenshot and its markup as a PNG file on my Mac.

Screens: 06-floating-editor.png, 08-save-panel.png

Depends: S-004

Acceptance:
- [manual] Save opens the macOS save panel with a timestamped filename and PNG format selected.
- [manual] The save panel appears as a sheet in front of the Floating Editor.
- [manual] Saving writes the visible screenshot and markup to the chosen local folder.
- [manual] The saved composition matches the editor preview, including window controls and device frame details.
- [manual] Cancel returns to the editor without losing the capture or edits.
- [manual] Save works offline and makes no network request.

UX:
- Flow: choose Save… -> macOS save panel opens with filename selected -> Save writes the file and returns to the Floating Editor; Cancel returns without saving.
- Surface: macOS save panel, a short task that needs a location and filename.
- States: filename is prefilled; write failures appear inline with a retry; cancellation keeps the editor unchanged.
- Words: "Save…", "Save", "Cancel", "Unable to save screenshot. Choose another location or try again.".
- Access: the save panel follows standard macOS keyboard behavior; VoiceOver announces the filename, destination, and error.

Status: done

### S-008 Drag a screenshot to the Desktop or a folder

As the user, I drag the labeled handle in the Floating Editor toolbar to the Desktop or a folder to create a PNG there.

Screens: 06-floating-editor.png

Depends: S-004

Acceptance:
- [manual] Dragging the toolbar handle to the Desktop or a Finder folder creates a PNG with the current markup.
- [manual] The dragged composition matches the editor preview, including window controls and device frame details.
- [manual] The suggested filename is timestamped and receives a unique suffix if that name already exists at the destination.
- [manual] Canceling a drag leaves the Floating Editor and screenshot unchanged.
- [snap] The handle shows “Drag to Save” beside a six-dot grip, making its draggable area clear.
- [snap] The drag handle has a tooltip explaining that it creates a file.

UX:
- Flow: drag the toolbar handle -> hover over Desktop/folder -> release to create PNG; cancel by returning to the editor.
- Surface: drag handle in the editor toolbar, the lightest interaction for creating a file in a chosen destination.
- States: handle shows a ready cursor while dragging over a valid destination; cancel returns to the editor with no change.
- Words: visible label and accessibility label "Drag to Save"; tooltip "Drag this screenshot to create a PNG file".
- Access: the same screenshot can also be saved with the Save… action; VoiceOver identifies the handle as "Drag to Save" and explains that it creates a PNG file.

Status: done

### S-009 Style screenshots and markups

As the user, I choose a markup color and style the screenshot against a configurable backdrop before copying, saving, or dragging it.

Acceptance:
- Markup color can be changed from a circular control in the toolbar; new marks default to red.
- Blur is a rectangular markup tool that obscures the selected screenshot area in the preview and exported image.
- The color control offers common swatches first and a custom macOS color picker.
- Background and Aspect Ratio open toolbar popovers with visual previews; Device Frame remains a toolbar menu and Fine Tune opens a toolbar popover. Styling controls follow Undo/Redo behind a separator; Copy, Save, and Drag to Save remain at the trailing end.
- Backdrop presets preview solid, gradient, and textured backgrounds as I choose them, including Coral, Lagoon, Lavender, Amber, Moss, Sand, Graphite Grid, and Rose Dots.
- Padding, screenshot corner radius, overall picture corner radius, shadow blur, and shadow opacity have adjustable values.
- Reset Appearance is a toolbar action immediately after Fine Tune. It sets Background to None, Aspect Ratio to Original, Device Frame to None, sets padding and both corner radii to zero, and disables Shadow with blur and opacity set to zero.
- The Fine Tune popover does not contain a Reset Appearance button.
- The default picture uses a textured linen backdrop and tighter padding.
- Aspect Ratio offers Original, 1:1, 4:3, and 16:9; the canvas adds space around the unchanged screenshot to match the selected ratio, and portrait images stay portrait.
- Optional Window, Mac, and phone frames are mutually exclusive. Window adds a standard macOS title bar with traffic lights.
- The Window frame uses the screenshot’s dominant sampled color.
- With the Window frame selected, the screenshot remains clipped inside its rounded lower corners even when Screenshot Corners is set to zero.
- Copy, Save, drag, and the editor preview use the same appearance settings.

UX:
- Flow: choose a markup tool and color in the toolbar -> open Background or Aspect Ratio to preview and choose, select Device Frame, adjust Fine Tune, or choose Reset Appearance -> Copy, Save, or drag.
- Surface: icon-only styling controls after Undo/Redo; Background and Aspect Ratio use preview popovers, Device Frame uses a menu, Fine Tune uses a popover for sliders, and Reset Appearance is a toolbar action immediately after Fine Tune.
- States: default is a linen backdrop with adjustable padding and shadow; Reset Appearance clears the backdrop, frame, padding, corner radii, and shadow, and restores the original aspect ratio; preview updates while settings change.
- Words: “Markup Color”, “Custom Color”, “Background”, “Padding”, “Screenshot Corners”, “Picture Corners”, “Shadow”, “Shadow Blur”, “Shadow Opacity”, “Aspect Ratio”, “Original”, “1:1”, “4:3”, “16:9”, “Device Frame”, “Fine Tune”, “Reset Appearance”.
- Access: color swatches and all backdrop controls are keyboard accessible and VoiceOver labeled.

Status: done

### S-011 Open a local image

As the user, I open an image from the menu bar and edit it in the Floating Editor.

Acceptance:
- [manual] Open Image… presents the macOS image picker and loads the selected image into the editor.
- [manual] The selected image supports the same markup, appearance, copy, save, and drag actions as a capture.
- [manual] Canceling the picker leaves the current editor unchanged; image data remains local.

UX:
- Flow: choose Open Image… or press Command-O -> select an image -> edit it in the Floating Editor.
- Surface: menu bar extra and standard macOS open panel.
- States: unsupported or unreadable images leave the current editor unchanged.
- Words: “Open Image…”, “Open”, “Cancel”.
- Access: the open panel follows standard macOS keyboard and VoiceOver behavior.

Status: done

### S-010 Reopen the last screenshot

As the user, I can choose whether Freeshots remembers the latest capture and reopen it from the menu bar.

Acceptance:
- Remember Last Screenshot is enabled by default and can be turned off in Settings.
- The last capture is stored as a local file in Application Support; preferences store only its name.
- Disabling Remember Last Screenshot removes the local image.
- Show Last Screenshot appears in the menu bar menu when a remembered capture exists.
- Choosing it opens the Floating Editor with the remembered image.

UX:
- Flow: enable Remember Last Screenshot in Settings -> capture -> menu bar item -> Show Last Screenshot -> editor opens.
- Surface: Settings toggle and menu bar command (toggle is one preference; command is an entry point).
- States: command is absent when no screenshot is stored or remembering is disabled.
- Words: “Remember Last Screenshot”, “Show Last Screenshot”.
- Access: both controls are keyboard navigable and VoiceOver labeled.

Status: done

### S-012 Name screenshots and show the name in the Floating Editor

As the user, I get a useful default name for each screenshot and can see the screenshot or open image name in the Floating Editor title bar.

Acceptance:
- [manual] Area and display captures use an Apple-style timestamped default name.
- [manual] Window capture uses the selected window's title when available, which can be a document name or browser tab title; otherwise it uses that window's app name.
- [manual] If the selected window and its app have no useful name, the screenshot uses the timestamped default name.
- [manual] Save and Drag to Save use the same screenshot name with a PNG extension.
- [manual] Open Image uses the selected file's name in the Floating Editor title bar.
- [manual] Window captures and opened images show their name in the Floating Editor title bar; area and display captures show the timestamped default; reopening the last screenshot restores its name.
- [manual] Names remain local to Freeshots.

UX:
- Flow: capture an area or display for a timestamped name, capture a window for its window name, or open an image for its file name -> name appears in the Floating Editor title bar -> Save or Drag to Save uses that name; choose another name in the standard save panel if needed.
- Surface: title bar, providing persistent context for the current screenshot.
- States: area and display captures use a timestamp; window capture prefers the selected window title then its owning app name, and falls back to a timestamp; opened images use their file name; long names follow standard macOS title truncation.
- Words: “Screenshot Name”, title bar shows the current name, Save and Drag to Save prefill the same name.
- Access: title is exposed through the standard window title for VoiceOver; save panel filename remains editable with standard keyboard behavior.

Status: done

### S-013 Show Freeshots in the app switcher while the Floating Editor is open

As the user, I can switch to the open screenshot editor with Command-Tab and quit Freeshots with Command-Q from the macOS app menu.

Acceptance:
- [manual] While the Floating Editor is open, Freeshots appears in the macOS app switcher.
- [manual] While the Floating Editor is open, the macOS menu bar shows the Freeshots app menu with Quit Freeshots and the Command-Q shortcut.
- [manual] Choosing Quit Freeshots or pressing Command-Q terminates Freeshots.
- [manual] Closing the Floating Editor returns Freeshots to its menu bar utility behavior while keeping the menu bar extra available.
- [manual] About and Settings windows can come in front of the Floating Editor when opened.

UX:
- Flow: open the Floating Editor -> switch to Freeshots with Command-Tab or choose Freeshots > Quit Freeshots / press Command-Q -> editor closes or app quits.
- Surface: standard macOS app menu, available while the editor is open.
- States: editor open makes Freeshots a regular app; closing the last window hides it from the app switcher and leaves the menu bar extra active.
- Words: “Freeshots”, “About Freeshots”, “Hide Freeshots”, “Quit Freeshots”.
- Access: Command-Tab uses the macOS app switcher; Quit Freeshots is available by keyboard and VoiceOver in the app menu.

Status: done

### S-015 Start Freeshots at login

As the user, I can choose to have Freeshots start automatically when I log in.

Screens: 09-general-settings.png

Acceptance:
- [snap] General settings show the startup toggle, status, and any approval action without scrolling.
- [manual] General settings include a Start Freeshots at Login option that is off by default.
- [manual] Turning the option on registers Freeshots as a macOS login item; turning it off removes the registration.
- [manual] Freeshots shows whether the login item is enabled or requires approval, and provides a direct way to open the Login Items section of System Settings when approval is needed.
- [manual] After login, Freeshots starts as its menu bar utility without opening a capture or editor window.
- [manual] The preference and registration remain consistent after quitting and reopening Freeshots.

UX:
- Flow: Settings -> General -> turn on Start Freeshots at Login -> approve in System Settings if requested -> Freeshots starts at the next login; turn it off to remove the login item.
- Surface: Settings toggle, because it changes one persistent app preference.
- States: off; enabled; approval required with an Open Login Items Settings action; registration failure with a short explanation and retry guidance.
- Words: “Start Freeshots at Login”, “Open Login Items Settings”.
- Access: the toggle and settings link are keyboard accessible and VoiceOver labeled; the enabled or approval-required state is stated in text.

Status: done

### S-016 Choose the interface appearance

As the user, I can have Freeshots follow macOS appearance or always use Light or Dark appearance.

Screens: 10-appearance-settings.png

Acceptance:
- [snap] Settings > Appearance offers System, Light, and Dark choices.
- [manual] System follows the current macOS appearance; Light and Dark keep Freeshots in the selected appearance.
- [manual] The selected appearance applies to the Floating Editor, Settings, and other Freeshots views, and remains selected after relaunch.
- [manual] System is selected by default for existing and new users.

UX:
- Flow: Settings -> Appearance -> select System, Light, or Dark -> Freeshots updates immediately; close Settings or choose another option.
- Surface: Appearance Settings tab, because this is a persistent app-wide preference.
- States: System is the default; Light and Dark apply immediately and remain selected after relaunch.
- Words: “Appearance”, “System”, “Light”, “Dark”.
- Access: native radio choices work by keyboard and VoiceOver; selection is not communicated by color alone.

Status: done

### S-017 Open an image from the clipboard

As the user, I open an image copied from another app in the Floating Editor.

Acceptance:
- [manual] Open from Clipboard is disabled unless the clipboard contains data AppKit can read as an image.
- [manual] After Copy places an image on the clipboard, Open from Clipboard becomes enabled in the menu bar menu.
- [manual] Open from Clipboard opens image data from the current clipboard in the Floating Editor.
- [manual] The image supports the existing markup, appearance, copy, save, and drag actions.
- [manual] When the clipboard has no readable image, the current editor remains unchanged and explains how to retry.
- [manual] Replacing an edited image asks before discarding markup; clipboard data stays local.

UX:
- Flow: menu bar -> Open from Clipboard (or Command-Shift-O) -> image opens in the Floating Editor; no image shows a retry message; canceling the discard prompt keeps editing.
- Surface: menu bar command, matching Open Image… and requiring no extra input.
- States: readable clipboard image opens; empty or unsupported clipboard shows “No image found on the clipboard. Copy an image and try again.”; unsaved markup uses the existing discard confirmation.
- Words: “Open from Clipboard”, “No image found on the clipboard. Copy an image and try again.”
- Access: keyboard and VoiceOver use the menu label; Command-Shift-O is shown in the menu.

Status: todo — implementation builds; clipboard interaction review is pending because you asked me not to run tests.

## M2 — Screenshot control and finishing

These stories extend the local screenshot workflow. The countdown is fixed at five seconds for the first version; the crop applies to captured screenshot pixels, not the styled canvas or its padding and frame.

### S-018 Capture after a five-second countdown

As the user, I start an area, window, or display capture with enough time to prepare the screen, and see a large countdown before the screenshot is taken.

Screens: 11-timed-capture.png

Depends: S-003

Acceptance:
- [manual] I can start a timed Area, Window, or Display capture from the menu bar.
- [manual] For Area and Window capture, the matching selection flow starts first; the five-second delay begins after I select the area or window.
- [manual] For Display capture, the display under the pointer when I choose the command is captured after a large, visible five-second countdown.
- [manual] The Freeshots countdown overlay is absent from the resulting screenshot.
- [manual] Escape cancels an active selection or countdown and returns to the desktop without opening the editor.
- [snap] The Freeshots display countdown is visually prominent, has sufficient contrast in Light and Dark appearances, and does not obscure the whole target.

UX:
- Flow: menu bar -> Capture Area/Window in 5 Seconds -> select an area or window -> native five-second delay -> capture opens in the Floating Editor; Capture Display in 5 Seconds -> large visible countdown -> capture opens in the Floating Editor; Escape cancels selection or countdown.
- Surface: macOS interactive selection for Area and Window, followed by a transparent screen-level Freeshots countdown overlay while the native delayed capture waits; Display uses the same overlay before capture.
- States: area/window selection begins immediately, then countdown shows 5, 4, 3, 2, 1; Display countdown shows 5, 4, 3, 2, 1; Escape cancels; capture errors use existing capture guidance; the Freeshots overlay is absent from the result.
- Words: “Capture Area in 5 Seconds”, “Capture Window in 5 Seconds”, “Capture Display in 5 Seconds”; accessible countdown announcement “Screenshot in 5 seconds”.
- Access: Escape cancels; VoiceOver announces the countdown without announcing every rapid visual transition; the countdown is readable without relying on color.

Status: done

### S-019 Crop the screenshot

As the user, I crop the captured screenshot to keep only the pixels I need, independently of its backdrop, padding, aspect ratio, or device frame.

Screens: 12-crop-tool.png

Depends: S-004

Acceptance:
- [manual] Crop lets me adjust a rectangular crop boundary over the source screenshot and apply or cancel it.
- [manual] Applying Crop changes the screenshot bounds used by markup, preview, Copy, Save, and Drag to Save; it does not crop or resize the surrounding backdrop, padding, or device frame.
- [manual] Undo restores the previous crop and screenshot bounds.
- [manual] Existing markup remains editable; marks outside the crop are excluded from the visible result and return if the crop is undone or expanded.
- [manual] Crop operates on the screenshot image before appearance styling and never resamples pixels unless required by export.
- [snap] Crop boundaries, handles, and the area outside the crop are distinguishable in Light and Dark appearances.

UX:
- Flow: Floating Editor -> Crop -> adjust rectangular bounds -> Apply or Escape to cancel -> continue markup or export; Command-Z undoes an applied crop.
- Surface: canvas tool, because the user adjusts the crop while watching the screenshot itself.
- States: crop bounds are visible; drag inside the crop to move it and drag a handle to resize that edge; Apply commits one undoable change; Escape cancels; no crop is applied until confirmed.
- Words: “Crop”, “Apply Crop”, “Cancel Crop”.
- Access: arrow keys resize the crop bounds and Shift-arrow moves them; VoiceOver announces the crop bounds and Apply/Cancel actions; handles have descriptive labels.

Status: done — build succeeds and the editor toolbar snapshot shows Crop; no automated tests were run per request.

### S-020 Copy text from a screenshot

As the user, I copy readable text from the current screenshot to the clipboard without sending the image off the Mac.

Screens: 13-copy-text.png

Depends: S-004

Acceptance:
- [manual] Copy Text from Screenshot recognizes text on-device and writes plain text to the clipboard.
- [manual] Recognition uses the current screenshot crop after Redact and Blur marks are applied; added markup labels, backdrops, and device frames are excluded.
- [manual] Recognized lines are returned in a predictable reading order with line breaks preserved where detected.
- [manual] The editor remains open after copying; success is quiet.
- [manual] When no text is recognized, the screenshot and existing clipboard contents remain unchanged and the editor explains that no text was found.
- [manual] Recognition works offline and makes no network request.
- [manual] Recognition failure leaves the screenshot and clipboard unchanged and offers a retry.

UX:
- Flow: Floating Editor -> Copy Text from Screenshot -> recognized plain text replaces clipboard contents; if no text is found, an inline message explains the result and the screenshot stays open.
- Surface: menu command and toolbar action, because both are direct ways to perform one action on the current screenshot.
- States: while recognition runs, the screenshot dims under an animated scan overlay labeled “Analyzing Screenshot”; success is quiet; no-text and failure messages are inline and leave the clipboard unchanged.
- Words: “Copy Text from Screenshot”, “No text found in this screenshot.”, “Unable to recognize text. Try again.”
- Access: toolbar action has a tooltip, keyboard command, and VoiceOver label; progress and result messages are announced accessibly.

Status: done — on-device Vision recognition is wired to the toolbar and menu; build succeeds; no automated tests were run per request.

### S-021 Show About Freeshots

As the user, I open About Freeshots to see the app identity, version, and the AI Badge used by the project.

Screens: 14-about-freeshots.png

Acceptance:
- [snap] About Freeshots shows the app name, version, and AI Badge image over an animated gradient.
- [manual] The background glow follows pointer movement with subtle parallax and settles when the pointer leaves.
- [manual] The badge image is bundled with the app and displayed without a network request.
- [manual] The bundled badge is displayed without visible source or license text.
- [manual] About Freeshots is available from the Freeshots app menu and the menu bar menu.
- [manual] About opens as a small, focused window that can be closed with Escape or the standard close button.

UX:
- Flow: Freeshots app menu or menu bar menu -> About Freeshots -> review app details and badge -> close the window.
- Surface: small About window, the standard place for stable app identity and version details.
- States: app name, version, and bundled badge appear immediately; the gradient animates and reacts to pointer movement unless Reduce Motion is enabled; no loading or network-dependent state.
- Words: “Freeshots”, “Version”; the badge has a VoiceOver description without a visible caption.
- Access: VoiceOver announces the app name, version, and badge description; the close button follows standard macOS behavior.

Status: updated — the About window uses an animated, pointer-reactive gradient, shows the app name, version, and badge, and honors Reduce Motion. No source or license credit is displayed.

## M3 — Appearance presets and session recapture

Approved design: [Saved appearance presets and recapture](superpowers/specs/2026-11-21-presets-and-recapture-design.md). These stories are implemented; verification evidence and remaining release checks are recorded in [the implementation report](verification/2026-11-21-presets-and-recapture.md). The user accepted the preset surfaces, defaults, and three independent session-only recapture commands. Implementation plans are linked from the design.

### S-022 Save an appearance preset

As the user, I save my current screenshot appearance under a name so I can use it again.

Screens: 15-appearance-presets-empty.png, 16-save-appearance-preset.png, 17-preset-name-error.png

Depends: S-009

Acceptance:
- [snap] The styling toolbar includes Presets; its empty popover shows No saved presets and Save Appearance Preset… without a permanent inspector.
- [manual] Save Appearance Preset… closes the popover and opens a naming sheet on the Floating Editor; Return saves and Escape cancels without changing the screenshot.
- [unit] A preset contains all ScreenshotAppearance values and excludes image pixels, crop, marks, markup settings, filename, capture targets, and interface appearance.
- [unit] Names are trimmed, 1–60 characters long, and unique without case distinctions; invalid names do not create or replace a preset.
- [unit] Versioned preset data round-trips locally; existing screenshotAppearance values survive migration unchanged.
- [manual] Presets survive relaunch independently of Remember Last Screenshot; failed writes retain the name for retry and leave the committed library intact.

UX:
- Flow: style screenshot -> Presets -> Save Appearance Preset… -> name -> Save; Escape cancels and returns focus to Presets.
- Surface: popover for choices tied to one control; sheet for the short naming task, opened after dismissing the popover.
- States: empty guidance; disabled saving without an image; inline invalid/duplicate-name and storage errors; saved preset becomes active.
- Words: “Appearance Presets”, “No saved presets”, “Save Appearance Preset…”, “Name”, “Save”, “Cancel”.
- Access: keyboard and VoiceOver reach every action; the sheet focuses its sole field and announces validation errors.

Status: implemented — automated checks and local synthetic UI checks pass; remaining manual and hardware checks are listed in the implementation report.

### S-023 Apply an appearance preset

As the user, I choose a saved preset to apply its complete appearance to the current screenshot.

Screens: 18-appearance-presets.png, 19-appearance-preset-applied.png

Depends: S-022

Acceptance:
- [manual] Choosing a preset applies it immediately and closes the popover without changing screenshot pixels, crop, marks, or the active markup tool.
- [unit] Applying a preset does not mutate its saved definition; appearance changes persist through the existing working-appearance preference for later captures and opened images.
- [unit] A later manual appearance change shows Custom while retaining the source preset for explicit updates; matching that source again restores its active state. Reset Appearance clears the source.
- [unit] Preset application is one chronological editor Undo/Redo step; interleaved markup, crop, and styling changes restore the correct image state and working appearance. Slider drags coalesce into one step.
- [snap] Preset rows show generic appearance previews, names, and active checkmarks; they never store or display screenshot-derived thumbnails. Preset names, management actions, row menus, and Undo remain readable in Light and Dark appearances using adaptive label colors.
- [manual] The list supports keyboard selection, full-name tooltips, native scrolling, and the Format > Appearance Presets entry point.

UX:
- Flow: Presets or Format > Appearance Presets -> choose a saved row -> screenshot updates; Command-Z restores the preceding editor state.
- Surface: anchored popover for a few related choices; canvas remains the result preview.
- States: active preset, Custom, unavailable stored library, and disabled application without an image.
- Words: “Appearance Presets”, “Custom”, “Unable to load saved presets.”
- Access: checkmark and VoiceOver selected state accompany color; previews are decorative; focus returns to Presets after choosing.

Status: implemented — automated checks and local synthetic UI checks pass; remaining manual and hardware checks are listed in the implementation report.

### S-024 Update a saved appearance preset

As the user, I explicitly replace my source preset's saved appearance with my current styling.

Screens: 20-update-appearance-preset.png

Depends: S-023

Acceptance:
- [manual] Update Preset is available from the source row and context menu only when current appearance differs from an existing source preset.
- [unit] Updating changes only the source preset's appearance, keeps its UUID, name, and order, and makes it active again.
- [manual] A successful update offers inline library Undo; a write failure preserves the saved definition and offers retry.

UX:
- Flow: apply preset -> adjust styling -> Presets -> Update Preset -> row becomes active; inline Undo restores the saved definition.
- Surface: action in the source row and its context menu; no confirmation modal.
- States: no source, unchanged source, modified source, update failure, and update with Undo.
- Words: “Update Preset”, “Preset updated”, “Undo”, “Unable to save presets. Try again.”
- Access: Update is keyboard reachable and names the source preset for VoiceOver; library Undo is distinct from screenshot Command-Z.

Status: implemented — automated checks and local synthetic UI checks pass; remaining manual and hardware checks are listed in the implementation report.

### S-025 Rename an appearance preset

As the user, I rename a saved preset without changing its appearance.

Screens: 21-rename-appearance-preset.png

Depends: S-022

Acceptance:
- [manual] Rename Preset… opens a sheet with the existing name selected; Return renames and Escape cancels.
- [unit] Rename uses the same validation as save, permits changing only capitalization, and preserves UUID, appearance, source association, and list order.
- [manual] A successful rename offers inline library Undo; failed persistence leaves the previous name intact and retains the typed name for retry.

UX:
- Flow: Presets -> select row -> Rename Preset… -> dismiss popover -> edit name in sheet -> Rename or Escape; return focus to Presets.
- Surface: row/context-menu action plus one naming sheet, with no nested modal.
- States: prefilled name, validation error, write error, renamed row with Undo.
- Words: “Rename Preset…”, “Name”, “Rename”, “Cancel”, “Preset renamed”, “Undo”.
- Access: name field receives focus; VoiceOver announces field errors and the updated row name.

Status: implemented — automated checks and local synthetic UI checks pass; remaining manual and hardware checks are listed in the implementation report.

### S-026 Delete an appearance preset

As the user, I remove a saved preset while keeping the current screenshot unchanged.

Screens: 22-delete-appearance-preset.png

Depends: S-022

Acceptance:
- [unit] Delete removes only the saved definition; deleting the source clears its association and shows Custom without changing the working appearance or screenshot.
- [manual] Delete Preset is available by row action/context menu and acts without confirmation, offering inline Undo for the latest library change until another library change or quit.
- [unit] Undo restores the definition and original order; library changes and their Undo persist transactionally and do not enter screenshot Command-Z history.
- [unit] Undo restores a deleted source association only while working appearance, source state, and editor-image generation are unchanged; otherwise it restores only the definition and order.
- [manual] Failure preserves the saved library and shows an inline retry message; deleting the last preset returns to the empty state.

UX:
- Flow: Presets -> Delete Preset -> row disappears -> inline Undo restores it.
- Surface: row/context-menu action with inline feedback because the deletion is undoable.
- States: saved rows, deletion with Undo, empty library, and persistence error.
- Words: “Delete Preset”, “Preset deleted”, “Undo”.
- Access: keyboard and VoiceOver can delete and undo; focus moves to the next row or Save Appearance Preset… when the list empties.

Status: implemented — automated checks and local synthetic UI checks pass; remaining manual and hardware checks are listed in the implementation report.

### S-027 Recapture the last area

As the user, I take a fresh screenshot of my last successful area selection without selecting it again.

Screens: 23-recapture-menu-empty.png, 24-recapture-menu-ready.png, 25-area-selection-metadata.png, 26-recapture-unavailable.png

Depends: S-003, S-018

Acceptance:
- [manual] Recapture Area appears in the menu bar and application File menu, disabled until a successful ordinary or timed area capture in this session; it remains available after window or screen capture.
- [unit] Only successful area capture establishes or replaces the in-memory area target. Canceled/failed capture, opening an image, and reopening a remembered screenshot do not change it; relaunch clears it.
- [manual] The area selector records the captured rectangle and participating displays. Ordinary drag captures on release; Shift-drag keeps optional edge adjustment, dimensions, keyboard controls, Return confirmation, and Escape cancellation from S-003.
- [manual] Recapture obtains fresh pixels of exactly the stored rectangle, regardless of pointer position or the previous screenshot crop; verify secondary and mixed-resolution displays and spanning regions.
- [unit] Initial and repeated spanning-area capture share the documented largest-participating-scale raster contract, outward pixel-grid rounding, and transparent display gaps.
- [unit] Display identity, geometry, scale, or rotation mismatches make the target unavailable without clamping, relocating it, or replacing another target.
- [manual] Recapture uses current appearance, fresh naming, full crop bounds, empty marks/history, and Solid Arrow. Unsaved-edit cancellation, permission failure, and capture failure preserve the previous editor; successful recapture follows Remember Last Screenshot.
- [manual] Freeshots selection/countdown/editor surfaces are absent from the result; repeated activation during capture does not start another operation.

UX:
- Flow: successful Capture Area -> Recapture Area command/shortcut -> existing discard prompt if necessary -> fresh screenshot in Floating Editor.
- Surface: direct menu command with no additional selection or confirmation on an untouched image.
- States: disabled at launch, ready, capture in progress, invalid display configuration, and capture/permission error.
- Words: “Recapture Area”, “The previous area is unavailable. Use Capture Area to select it again.”
- Access: menu state and errors are announced by VoiceOver; original selection retains keyboard and accessible bounds controls.

Status: implemented — automated checks and local synthetic UI checks pass; remaining manual and hardware checks are listed in the implementation report.

### S-028 Recapture the last window

As the user, I take a fresh screenshot of the same window after its content, size, or position changes.

Screens: 24-recapture-menu-ready.png, 26-recapture-unavailable.png, 27-window-selection-metadata.png

Depends: S-003, S-027

Acceptance:
- [unit] Successful ordinary/timed window capture records the actual window ID and owning process launch identity; failed/canceled selection does not replace any target. Targets for area and screen remain independent.
- [manual] Window selection highlights the target, offers pointer and keyboard confirmation, and cancels with Escape without adding Accessibility or Input Monitoring permission.
- [manual] Recapture Window follows the original window's current position and size, captures its content when overlapped, and uses the current Include Window Shadow preference.
- [unit] A closed, minimized, off-Space, or identity-mismatched window is unavailable; a same-title replacement never becomes the target automatically. Temporary unavailability retains the record.
- [manual] The command is present but disabled until an available target exists in this session and never raises/unminimizes windows or switches Spaces.
- [manual] Fresh-editor, unsaved-edit, permission, error, overlay-exclusion, and duplicate-activation behavior matches S-027; unrelated target records remain unchanged.

UX:
- Flow: successful Capture Window -> Recapture Window command/shortcut -> fresh screenshot of the same window in Floating Editor.
- Surface: direct menu command; ordinary window selection remains a lightweight overlay with authoritative target identity.
- States: no target, ready, temporarily unavailable, permanently closed target, and capture failure.
- Words: “Recapture Window”, “The previous window is unavailable. Use Capture Window to select a window.”
- Access: matching labels in menus and Settings; disabled state and failures exposed to VoiceOver; window selection has a keyboard path.

Status: implemented — automated checks and local synthetic UI checks pass; remaining manual and hardware checks are listed in the implementation report.

### S-029 Recapture the last screen

As the user, I take a fresh screenshot of the same display without moving my pointer back to it.

Screens: 24-recapture-menu-ready.png, 26-recapture-unavailable.png

Depends: S-003, S-027

Acceptance:
- [unit] Successful ordinary/timed display capture records stable identity for the actual captured display; screen-list reordering and pointer movement do not change that identity.
- [manual] Recapture Screen captures that display's current full bounds at its current native pixel dimensions, including after a resolution change.
- [unit] Disconnecting the display makes recapture unavailable; reconnecting the same display can restore it within the session. There is no fallback to another display.
- [manual] The command is present but disabled before a successful matching capture since launch; area and window captures do not replace or clear the screen target.
- [manual] Fresh-editor, unsaved-edit, permission, error, overlay-exclusion, and duplicate-activation behavior matches S-027; relaunch clears all three targets.

UX:
- Flow: successful Capture Display -> Recapture Screen command/shortcut -> fresh screenshot of that display in Floating Editor.
- Surface: direct menu command, independent of pointer location.
- States: no target, ready, disconnected target, reconnected target, and capture failure.
- Words: “Recapture Screen”, “The previous screen is unavailable. Reconnect it or use Capture Display.”
- Access: the requested Recapture Screen name is used consistently for this action in menus, Settings, and VoiceOver.

Status: implemented — automated checks and local synthetic UI checks pass; remaining manual and hardware checks are listed in the implementation report.

### S-030 Assign independent recapture shortcuts

As the user, I configure a separate global shortcut for each recapture action.

Screens: 28-recapture-shortcut-settings.png, 29-recapture-shortcut-conflict.png

Depends: S-002, S-027, S-028, S-029

Acceptance:
- [snap] Keyboard Shortcuts settings show three recapture rows alongside the original capture rows; defaults are Control-Option-Command-4, -5, and -6 respectively.
- [unit] Existing capture shortcut storage keys, identifiers, and saved bindings migrate unchanged; defaults are supplied for new recapture actions only.
- [unit] A conflicting or unregistrable new default becomes a persistent unassigned state shown as Not Set; existing assignments take precedence and remain unchanged.
- [unit] Assignments detect conflicts across all six actions and system registration failures, preserve the previous working binding, and persist after relaunch.
- [manual] Each enabled global shortcut works from another app and triggers one capture even while the editor is active. Every invocation revalidates availability: a recovered target can be captured, a target that remains unavailable is a quiet no-op, and a newly detected loss shows the design's status message.
- [manual] Menu items display current assignments; Restore Defaults restores all six actions and reports registration conflicts inline.
- [unit] Restore Defaults commits all six saved bindings only on full success; failure leaves the saved set unchanged and attempts restoration of every prior live registration, reporting any registration or rollback refusal inline.

UX:
- Flow: Settings -> Keyboard Shortcuts -> record a recapture shortcut -> use it globally; Escape cancels recording.
- Surface: existing native Settings tab and recorder controls; no new preferences window.
- States: assigned, recording, conflict, registration failure, and unavailable target at execution.
- Words: “Recapture Area”, “Recapture Window”, “Recapture Screen”, “Restore Defaults”; reuse existing shortcut error wording.
- Access: labels match menu actions; recorders work by keyboard and announce current keys, recording state, and conflicts.

Status: implemented — automated checks and local synthetic UI checks pass; remaining manual and hardware checks are listed in the implementation report.

## Later

- **V2:** Record a display, window, or area as a local video; preview and save or drag the clip. Audio, camera, and video editing scope remain undecided.
- Consider screenshot history, scrolling screenshots, pinning, and capture guides only after the capture, crop, and text-copy flows are complete.

## Dropped

- Cloud uploads, share links, accounts, sync, analytics, and telemetry.
- Search, scrolling capture, and multi-image composition.

### S-014 Check Screen Recording access on first launch

As a new user, I can grant Screen Recording access before capturing, or skip and grant it later.

Acceptance:
- [manual] On first launch without Screen Recording access, Freeshots opens a permission window before the capture menu is used.
- [manual] The window explains why Screen Recording access is needed and opens the matching System Settings pane.
- [manual] The window checks for access while open and continues automatically after access is granted.
- [manual] Skip for Now closes the window and leaves capture available; attempting capture explains how to grant access.
- [manual] Freeshots does not show the first launch window again after access is granted or the user skips.
- [manual] Settings shows current Screen Recording access and includes Check Permissions Again and Open Screen Recording Settings actions.

UX:
- Flow: first launch without access -> permission window -> Open System Settings -> grant access -> window continues; or Skip for Now -> menu bar capture -> permission guidance if capture is attempted.
- Surface: first launch window, a short task that should complete or be skipped before continuing.
- States: missing access explains the reason and offers Open System Settings and Skip for Now; granted access confirms readiness and continues; closing while access is missing counts as skipping.
- Words: “Screen Recording Access”, “Allow Screen Recording”, “Open System Settings”, “Skip for Now”, “Screen Recording is ready”, “Continue”, “Check Permissions Again”.
- Access: Continue is the default action when access is granted; Escape skips; controls are keyboard navigable and VoiceOver labeled.

Status: dropped

Toolbar popup interaction:
- Markup Color, Background, Aspect Ratio, Device Frame, and Fine Tune open on hover or click.
- Popovers stay open while crossing from the button into the content and dismiss after leaving both.
