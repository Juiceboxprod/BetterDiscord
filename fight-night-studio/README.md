# Fight Night Graphics Studio

Local-first graphics generator for independent wrestling events, by Mad Motion Media.
Enter the card once; get consistent match, poster, winner and countdown graphics in four sizes.

## Run it on a Mac

**No install:** double-click `release/FightNightStudio.html` (Chrome or Safari). It is a single
self-contained file that needs no server and no internet.

**From source** (Node 20.19+ or 22.12+, from nodejs.org):

```sh
npm install
npm run dev        # editor with live reload, http://localhost:5173
npm run build      # rebuild release/FightNightStudio.html
npm start          # serve the build at http://localhost:4173
```

`npm start` and `Start Fight Night Studio.command` prefer your private build if one exists.
If macOS blocks the `.command` file, right-click it and choose Open.

## Workflow

1. **Events → New event** (or start from the fictional demo).
2. **Event** tab: title, date, time, venue, broadcast line, countdown word.
3. **Brand** tab: the promotion's name, logo, colours, optional headline font.
4. **Card** tab: matches, names, portraits, championship, stipulation, result, main event.
5. Pick a theme (event-wide, or override one graphic) and a size.
6. Fine-tune: drag portraits to reframe, scroll to zoom, Shift-drag to move the frame, drag text and
   logo, arrow keys to nudge. The inspector has text/colour overrides, alignment, mirror, hide and
   **Set face point**. Edits are stored per graphic and per size.
7. Read **Checks** (low resolution, tiny text, safe margin, covered face, missing portrait).
8. **Export**: one graphic, one match or the whole event; PNG, JPEG, transparent PNG; MP4.

Transparent **cutout PNGs** give the best results. Photos with backgrounds work and are feathered
into the layout.

## Files and storage

- Work autosaves in the browser (IndexedDB) on this computer. Browsers can clear it, so press
  **Save** and keep the `.fightnight` file for every client event.
- A `.fightnight` file is a zip: `project.json` plus your original uploads, unmodified.
- Fonts are not packed into project files. Reinstall them on another computer.
- Batch exports are one zip: `event/match/design/theme/size/file`. Names carry a timestamp.

## Mad Motion private build

Put `logo.png` and your Art Dystopia font in `private-brand/` and run `npm run build`. This writes
`deliverables/FightNightStudio-MadMotion.html` with your logo in the header and the font installed.
Both folders are git-ignored. **Do not send that file to customers.**

## Adding a design

- A new theme: add one `Theme` object in `src/render/themes.ts` and its id to `ThemeId`.
- A new template: add a layout function in `src/render/layouts.ts` that returns layers, and list it
  in `listGraphics` (`src/model.ts`). Editor, checks, batch export and save files work with layers,
  so they need no changes. Motion timing is per layer role (`src/render/motion.ts`).

## Tests

```sh
npm test            # unit tests: text fitting, cropping, naming
npm run build && npm run e2e   # drives the built app; needs `npx playwright install chromium` and ffprobe
```
