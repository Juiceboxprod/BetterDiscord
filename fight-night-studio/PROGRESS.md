# Progress

_Last updated 2026-12-30._

## Done
- Editor: events, brand, card (singles, tag), themes, per-graphic/per-size overrides, undo/redo,
  autosave, event library, `.fightnight` save/open, checks panel, responsive layout.
- Templates: singles, tag, main event poster, winner, countdown × Main Event, Underground,
  Championship × 4:5, 1:1, 9:16, 16:9.
- Export: PNG, JPEG, transparent PNG, batch zip, 7 s H.264 MP4, transparent PNG sequence.
- Single-file build, private Mad Motion build, Mac launcher, docs.

## Verified (Linux, Playwright Chromium)
`npm test` 27/27. `npm run e2e` 27/27. Contact sheets of all demo graphics in all themes and sizes
inspected by eye, plus opaque-photo versions in Main Event, long/short names, recoloured themes,
MP4 frames and a phone screenshot.

## Not verified
- macOS, Safari, Firefox, real iPhone/iPad. (Safari MP4 export and the `.command` launcher are untested.)
- Real client photos, logos and the Art Dystopia font (not supplied).
- Font upload through the UI has no automated test.
- Alpha sequence not imported into Premiere or After Effects.
- Very large cards (more than ~8 matches) and very large photo sets.
- The hosted preview's save prompt (needs a signed-in viewer).

## Known limits
- Face detection is an estimate (cutouts) or a default point (photos); use Set face point.
- HEIC only loads where the browser supports it; export JPEG from Photos otherwise.
- Championship theme small tracked text is delicate on phones.
- Tag partners overlap heavily in 9:16; nudge or swap them if a face is hidden.

## Resume here
See ROADMAP.md item 1.
