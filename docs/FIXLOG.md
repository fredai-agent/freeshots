# Fix log

## Area selection left part of a 4K TV undimmed

Symptom: on an external 4K TV, the area-selection shade did not cover the full width, and the screenshot was not the region on screen. Changing display scaling on a single local display did not reproduce it.

Cause: one overlay window used the union of every display. With separate Spaces, macOS keeps that window on a single display. Created from a Retina screen, the same window also keeps that screen's backing scale, so on a 1× TV the shade covers only part of the width and the drag no longer matches display points.

Fix: put one overlay on each display, created on that display, and keep one selection in desktop points clamped to the union of the displays. Derive capture bounds from the same AppKit frames, and use the backing-store scale when it disagrees with `backingScaleFactor`.

Rule: never cover multiple displays with one selection window. Create each shade on its own screen and capture in that screen's point frame.

## Screen Recording access was never requested

Symptom: Freeshots showed a Screen Recording message, but no prompt appeared and the app was absent from the Screen Recording list.

Cause: the capture path only called `CGPreflightScreenCaptureAccess()`, which checks access without requesting it.

Fix: call `CGRequestScreenCaptureAccess()` on the first capture attempt, expose a direct System Settings action after denial, and show live permission state in Settings.

Rule: always request Screen Recording access at capture time after a failed preflight; never treat a preflight check as a permission request.

## Device frame shadow darkened the window controls

Symptom: enabling Shadow made the traffic lights on a Window frame look darker.

Cause: the shadow was applied to the whole frame view, including its controls.

Fix: draw the shadow from the rounded frame silhouette underneath the controls.

Rule: always apply a device frame shadow to its rounded backing shape, not to the composed frame view.

## Fine Tune hid shadow controls when Shadow was off

Symptom: Shadow Blur and Shadow Opacity disappeared when Shadow was disabled, and the popover required scrolling to reach them.

Cause: disabled shadow settings were conditionally removed and the popover could size too short.

Fix: keep both sliders visible and disabled when Shadow is off, and give Fine Tune enough height to show all settings.

Rule: keep dependent appearance controls visible and disable them when their parent setting is off.

## Remembered screenshots exceeded the preferences size limit

Symptom: macOS logged that Freeshots attempted to store at least 4 MB in UserDefaults, and large screenshots could not be remembered reliably.

Cause: the full TIFF image was stored as a UserDefaults value.

Fix: store the TIFF under the app's local Application Support directory and keep only the screenshot name in UserDefaults; remove the obsolete image preference.

Rule: store screenshot bytes in a local file and reserve UserDefaults for small preferences and identifiers.

## Clipboard import menu state stayed disabled after Copy

Symptom: Open from Clipboard remained disabled after Copy placed an image on the clipboard.

Cause: the menu depended on a computed pasteboard check that SwiftUI did not observe for changes.

Fix: store clipboard image availability as observable state, refresh it after Freeshots copies an image and when the menu opens, and check again when importing.

Rule: refresh observable clipboard state after app writes and before clipboard actions; do not rely on an unobserved computed pasteboard value to redraw a menu.

## Crop selected the wrong screenshot region

Symptom: the crop selection moved correctly, but applying it showed a different part of the screenshot.

Cause: the normalized crop's top-origin Y coordinate was inverted when converting to CGImage pixel coordinates.

Fix: map the crop's `minY` directly to the CGImage pixel row, and keep the drag gesture in a named canvas coordinate space.

Rule: always convert crop coordinates using the target image API's documented origin; do not invert Y unless that API uses a bottom-origin coordinate system.


## Editor toolbar exposed one repeated accessibility label

Symptom: Accessibility inspection reported every toolbar button as “Screenshot editing tools”.

Cause: the containing toolbar supplied a label without containing its children's accessibility elements.

Fix: give the toolbar containment semantics so each button keeps its own label.

Rule: inspect individual accessibility controls after labeling a composite container.

## Restored shortcuts stopped dispatching after a failed reset

Symptom: Restore Defaults failed, restored the previous Carbon registration, and its shortcut still did nothing.

Cause: dispatch treated the reset error as proof that the current registration was unavailable.

Fix: dispatch registered actions through the common availability check; retain the inline registration error separately. A regression test verifies one dispatch after rollback.

Rule: report a failed settings operation without disabling a successfully restored working configuration.

## A disconnected display could crash target lookup

Symptom: looking up a display whose ID disappeared could unwrap a nil display UUID.

Cause: CGDisplayCreateUUIDFromDisplayID can return nil for an unavailable ID.

Fix: return an empty identity and skip it when constructing display snapshots; a regression test with UInt32.max failed before the fix and passes afterward.

Rule: revalidate optional OS identities instead of force-unwrapping them across hardware changes.

## Area selection showed point dimensions

Symptom: a Retina selection displayed its logical point dimensions instead of its captured pixel dimensions.

Cause: the selector label bypassed AreaRasterLayout.

Fix: derive the label from the same backing-scale and outward-rounding calculation as capture, verified with a fractional-origin Retina fixture.

Rule: derive capture dimensions from the actual raster contract used to export pixels.


## Area capture required an extra confirmation

Symptom: a normal area drag left a resizable rectangle instead of taking the screenshot on release.

Cause: the recapture selector made adjustment and confirmation mandatory for every drag.

Fix: capture ordinary drags on mouse release. Holding Shift through release opts into the adjustable rectangle; later moves/resizes remain adjustable without Shift until Return or Capture. Keyboard selection and Escape cancellation remain available. Event-driven regression tests cover ordinary release, Shift adjustment/resizing, and releasing Shift before mouse-up.

Rule: preserve the quick drag-and-release capture path; make precision adjustment optional.


## Appearance preset actions were hard to read

Symptom: preset management actions used blue text that lost contrast against the popover material, especially in Dark appearance.

Cause: borderless buttons inherited the app's accent tint.

Fix: use the adaptive primary label color as the preset popover's tint, including row action menus and library Undo. Keep native disabled-state styling.

Verification: the release build and grid lint pass. Native screenshots `build/review/preset-colors/presets-update-light-verified.native-19274.png` and `presets-delete-dark.native-19247.png` show readable management actions, row menus, and Undo in Light and Dark appearances.

Rule: menu-style actions on translucent surfaces use semantic label colors rather than accent-colored text.


## Area selection had a heavy double outline

Symptom: the area boundary looked like stacked black and white frames.

Cause: the selector stroked the rectangle twice, first in black at 3 pt and then in white at 1 pt.

Fix: draw one 1 pt white outline with a soft, low-opacity shadow. Restore the graphics state afterward so the shadow does not affect handles or labels.

Verification: release build and grid lint pass. Native previews over light and dark backgrounds show one clean edge in both ordinary dragging and Shift adjustment; see `build/review/area-outline/contact-sheet.png`.

Rule: capture boundaries use a single light edge; use subtle shadow and exterior dimming for separation from screen content.
