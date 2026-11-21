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
