# Recapture feasibility

Checked locally during implementation, 2026-11-21. No screenshot data is committed or sent anywhere.

- `swift tools/recapture_probe.swift --help`: succeeds without asking for access or capturing pixels.
- `--list`: Screen Recording access is granted to the local tool. Public `SCShareableContent` and CoreGraphics display metadata work. One display is available: 2560×1440 logical points, scale 2, rotation 0.
- `--test-window --output build/review/recapture-probe`: captured only the probe's own synthetic window using `SCScreenshotManager.captureScreenshot(contentFilter:configuration:)`. Its 400×272 point frame produced an 800×544 PNG with shadows disabled. The owning process launch identity is available through NSRunningApplication.
- `captureScreenshot(rect:configuration:)` and filtered screenshot APIs compile against the installed SDK and are available from macOS 26. A display source rectangle is in display-local logical points. Public window filters let an overlapped window be captured independently.
- Area output will use per-display filtered captures and local composition to enforce the approved uniform largest-participating backing scale and transparent gaps. This avoids assuming the global-rectangle API's mixed-scale defaults.
- Target coordinates use CoreGraphics desktop coordinates (top-left); selector views convert from AppKit's bottom-left coordinate system using the primary display's height, preserving negative origins.
- Selection runs inside this app's own overlay windows with local events. It does not require Accessibility or Input Monitoring. Hide/close selector and countdown windows before querying content/capturing.

## Pending physical checks

Only one display is connected. Mixed-scale spanning areas, rotation, reconnects, and multiple physical displays remain manual checks; numerical layout and availability transitions have independent fixture tests in the implementation. Off-Space and same-process window-ID reuse are not reproducibly forced by this probe; match window ID, PID, and process launch date and do not substitute by title. Do not claim these physical checks passed based on fixture tests.

## Live integration result

`tools/check-recapture-runtime.py` passed against a separately bundled synthetic source app, using real registered global keys while that source app was active. Recapture Window changed from 800×544 to 1000×664 pixels after the same window resized. Interleaved Recapture Area remained 200×160 pixels and retained its independent target. Both captured the changed blue-to-green source pixels, with one accepted capture per keypress. Seven captures passed, including ordinary window/area selection and a 5120×2880 Recapture Screen against an opaque synthetic full-display cover. Expected backing dimensions came independently from CGDisplayCopyDisplayMode.pixelWidth/pixelHeight; CGDisplayPixelsWide reported logical dimensions on this scaled display. Hiding the editor before area capture also excluded its composition and controls from the captured pixels.

The synthetic source must be a proper app bundle: a bare Swift interpreter/tool process is not a reliable NSRunningApplication activation/launch-identity fixture. The harness builds and signs this fixture inside build/, installs nothing, and keeps source metadata and reports local. It uses isolated preview preferences and does not remember screenshots.
