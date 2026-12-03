# HIG 18 implementation and acceptance

Version: 0.4.1 (18). Reference: `/Users/doushun/Downloads/one_thing_apple_hig (1).html`.
Visual exception explicitly requested: keep our generated map and placement system; trees follow the approved map image; cottage and hall must differ. Latest steering: original littlecity.io UFO, replacing only the alien with a cat.

## Panel function comparison

| Reference | Native implementation |
|---|---|
| 356 px three-zone panel | 356 pt SwiftUI panel; 97 pt header; 128 pt separate mini-map; grouped queue |
| Pause/resume, complete, interrupt micro-buttons | Header controls call the existing tested state machine |
| Complete → feedback → archive/skip | Completion no longer bypasses feedback; queue remains present while reviewing |
| Interrupted task optionally requeued | Preserves title, duration and exact binding |
| Inline replacement confirmation | Returns current task to queue before starting the selected task |
| Task title + Enter/add button; 25m/1h/2h | Two-row footer with native menu for binding |
| Domain + exact milestone binding; unbound option | Optional Codable domainID/milestoneID; validates ownership; archived on correct domain even after browsing elsewhere |
| Domain switch updates next task default | Mini-map cycles domains; map dock selection updates footer default |
| Successful bound task plants a tree, advances exact milestone | No tree for unbound or interrupted tasks; 45-minute threshold for oak; caps progress |
| History, duration, notes | Dedicated grouped history view |
| Day/night and expanded/collapsed modes | Native preferences, popover and real transparent NSPanel |

HTML fake desktop/menu bar and preview-only speed/time-up buttons are demonstration scaffolding, not copied into the real macOS desktop. Clock lifecycle tests exercise time-up and overtime without artificial demo data.

## Map functions and artwork

- Floating left theme/zoom controls, right milestone/new-domain/close controls, bottom domain dock.
- Zoom range 0.48–3.0, 1.28 multiplier; pointer pan, wheel zoom and magnify retained.
- Milestone click enters placement directly; default new milestone is a 15-step watchtower, then detail inspector. Water clicks snap onto selected land as in HTML.
- New domain generates immediately, retains earlier domains, adds starter milestone and route, focuses the camera.
- Inspector supports progress and completion, achievement appearance changes. Existing notes/export metadata and roof colors remain available.
- The native building toolbar remains as requested: placement ghost, rotation, three-floor house limit, separate pine/oak, erase, undo, town generation. Undo changes only city pieces, never focus history.
- Trees: vector silhouettes and seven quantized pigment layers extracted from the exact user-supplied image by `Scripts/Atlas/trace-trees.py`. Cumulative masks preserve thin ink strokes. No runtime bitmap tree or full-map screenshot.
- Hall: upstream generated geometry with two-storey main block and one-storey entrance wing, compressed within the existing two-cell footprint. Cottage remains single-storey with one long roof.
- UFO upstream pinned commit `3b2029e6a7f8a4a5ccaa5c98623becf3e674f595`: saucer, dome, lights0, lights1 unchanged numerically. Custom cat mesh replaces alien, rendered at the original seat. No enlarged custom glass bubble. Native triangle drawing is not the upstream WebGL postprocessing renderer, so pixel-identical shader appearance is not asserted.

## Verification

47 automated tests passed (`.build/hig18-tests.log`): lifecycle, pause/time-up/overtime, replacement, feedback return, archive, sleep, persistence failure, export retry; domain expansion/routes; exact bound milestone and cross-domain rejection; unbound and interrupted behavior; city collision/water/stacking/undo/round-trip; old JSON compatibility; transparency and HIG panel sizing; vector resources; native menu-bar icon rasterization.

Native offscreen rendering checked day/night panel, feedback panel, day/night map, tree/building/UFO catalog and map close-up. Artifacts: `.impeccable/review/hig18/`. The renderer uses isolated temporary data, not the official user store. Source: `Scripts/Atlas/HIGReview.swift` (compile alongside Core Swift sources).

Live UI automation attempted both reference-browser access and a separately packaged QA app; the tool timed out/expired. No successful end-to-end mouse/keyboard run is claimed for build 18. The official user process was not terminated or restarted, and the user's previous QA data was not overwritten. Pixel-perfect visual acceptance remains a user review rather than an automated pass.

Package: `.build/OneThing.app`, plist valid and strict ad-hoc signature verified in `.build/hig18-package.log`.
