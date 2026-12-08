# Eduma Web Port Progress

Updated: 2026-12-08

## Constraints

- Treat `../eduma` and all of its submodules as read-only. Source builds must use a disposable copy.
- Simple pages stay native to Jaspr; Canvas, Notes, and new AI chat stay in the shared Flutter embed.
- Keep web navigation, keyboard/viewport behavior, loading/error/empty states, and mobile interactions usable and source-consistent.

## Current State

- Target worktree was clean before this session; the latest web session added `/dashboard` routing.
- `fvm dart test`: 52 tests passed.
- `fvm dart analyze`: no errors; 22 pre-existing `prefer_html_components` infos.
- System `dart test` uses Dart 3.14 and cannot resolve the pinned Jaspr dependency set; use FVM 3.47.9 for Jaspr checks.
- `web/flutter/` is ignored and was built from an older source snapshot. It has now been rebuilt successfully from a disposable copy using Flutter 3.50.1 and `--no-wasm-dry-run`. The sibling source checkout and submodule were not modified; the `share_handler` submodule contains local edits that were preserved in the temporary copy.
- Jaspr dev server is live at `http://localhost:8080`; first-run client compilation completed successfully.
- The latest source notification shortcut change is Android-only and was not ported to the Jaspr notifications screen. Current source fixes in embedded Notes/web code are included in the freshly built Flutter bundle.
- The source's Dec 2026 alternate support addresses were missing from web-bundled legal fallbacks; those addresses are now present, and the Privacy primary mailto was corrected.
- The latest-source Flutter release output was rebuilt in a disposable checkout. Its `main.dart.js` SHA-256 and complete asset manifests match the ignored `web/flutter` bundle; only the per-build ID marker differs.

## Changes This Session

- Dialogs now read the browser visual viewport and size/center against it so mobile virtual keyboards do not obscure the active dialog. Focused Dart analysis passes.
- Viewport metrics now initialize at client startup and also constrain custom Calendar/Library overlay sheets, not only native `<dialog>` elements.
- Library initial load now renders accessible skeleton book cards instead of an empty grid. Focused analysis passes.
- Touch devices now always expose the Space-card More action in list and pinned views; grid already did so. Desktop hover/focus behavior remains unchanged.
- Web Privacy, Terms, and Refund fallback documents now include the source-verified support addresses without replacing the existing cautious draft text.

## Next Checks

- Browser smoke checks: `/sign-in`, `/forgot-password`, `/verify-email`, `/legalDocument`, `/notifications`, and `/library` return 200; no horizontal overflow at the integrated mobile viewport. Authenticated Library catalog and embed/back behavior still require a valid session.
- Legal Terms fallback renders the three correct `mailto:` links.
- Simulated 320px visual viewport: native dialog bounds are 8–312px; custom overlay backdrop is 320px; a 900px sheet body scrolls within a 288px sheet at y=16–304.
- Live CSS check confirms touch More controls for list, grid, and pinned space cards, while desktop list/pinned controls remain hidden until hover/focus.
- Startup browser check confirms `visualViewport` dimensions are published to root CSS variables and no document horizontal overflow exists.
- In-app browser Back from Forgot Password returns to Sign In.
- Final verification: `fvm dart test` passes all 52 tests; `fvm dart analyze` has no errors (22 existing infos); `git diff --check` passes.
- Keep `../eduma` and all submodule changes untouched; the source `share_handler` edits predate this task and remain preserved.
- Authenticated Library catalog behavior and embedded Canvas/Notes in-app Back still need a signed-in browser session for direct end-to-end verification.