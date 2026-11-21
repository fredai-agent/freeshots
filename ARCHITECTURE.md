# Architecture

## Targets

- `Freeshots` is one Swift Package executable and one menu bar app. There are no extensions or external dependencies.

## Layers

- `App.swift` owns SwiftUI scenes, the floating panel, and capture workflow state.
- `ScreenCaptureService.swift` owns Screen Recording authorization, typed capture requests, timing, and ScreenCaptureKit screenshots. Its Area and Window extensions own native raster composition and exact target lookup.
- `CaptureTarget.swift` and `AreaRasterLayout.swift` in FreeshotsCore own pure target identity, in-memory session state, display validity and cross-display pixel layout.
- `AreaCaptureSelector.swift` and `WindowCaptureSelector.swift` own local, accessible AppKit selection overlays. They use their own windows/events and add no Accessibility or Input Monitoring permission.
- `AppearancePreset.swift` owns preset values and validation; `AppearancePresetStore.swift` owns atomic local storage; `AppearancePresetController.swift` owns explicit management and guarded library Undo.
- `ScreenshotEditHistory.swift` owns value snapshots of marks, crop, appearance and source preset. MarkupDocument publishes the current state and gesture grouping.
- `AppearancePresetsView.swift` owns the popover and naming sheet. `EditorMenuCommands.swift` owns shared menu entry points and the ObservableObject bridge for native menu state.
- `ShortcutConfiguration.swift` owns six-action migration, nullable assignments, conflict checks and atomic saved-binding updates; Hotkeys.swift owns its Carbon adapter.
- `Hotkeys.swift` also owns the shortcut recorder control and publishes saved assignments to the native menu bridge.
- `Markup.swift` owns annotation state, undo/redo, hit testing, and the editor canvas.
- `ScreenshotRenderer.swift` flattens annotations into exportable PNG pixels.
- `ScreenshotDragView.swift` supplies PNG file promises to Finder and other local drop targets.
- `DesignKit/` and `UI/` contain reusable visual components and tokens.

## Dependency direction

Views and `CaptureCoordinator` depend on feature modules. Feature modules do not depend on app scenes. `ScreenshotRenderer` accepts an image and annotation values; it does not read app state. The app uses only system frameworks and local file/clipboard APIs.

## Seams

- `ScreenCaptureService.capture(_:)` is the OS capture boundary.
- `ScreenshotRenderer.pngData(image:annotations:)` is the output boundary for clipboard, save, and drag.
- `HotkeyCenter` is the Carbon shortcut boundary.

## Local verification

`swift test` exercises pure rules and app orchestration through injected OS/storage boundaries. `tools/recapture_probe.swift` probes public capture APIs using local synthetic windows. `tools/check-recapture-runtime.py` drives real global keys and captures a separate synthetic app, keeping ordinary preferences and remembered screenshots untouched. `tools/review-ui.swift` is a local Accessibility test helper; the shipped capture features require only Screen Recording permission. Review screenshots and metadata remain under ignored build/review/.
