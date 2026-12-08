# Isomer v1 decisions
Mockup: `design/mockup-v1/index.html`. The picker shows the same state.

## Brief (round 1)
- A new version of the app window: one window, fixed size in every step, black and white, OLED black.
- Design system taken from Horion (`horion-v17/design/design-system/`): Geist, text sizes 15 · 12 · 11, weights 400 · 500, radii 7 · 9 · 13, controls 30 high, the white filled primary button, grey raised secondary buttons with a faint edge, neutral greys with no hue, the focus blue only for focus.
- Flow: start (one big placeholder in the middle) → drop a file → choose the format from a menu → Convert → converting screen → done.
- Layouts: "one thing in the middle that guides you" (preferred) or "input left, output right" (the sketch), plus two more.
- Motion: short, smooth, minimal, no showy entrances.
- Repeating patterns across the whole UI.

## Screens
Scene "Screen map" in the mockup shows all of them with the current picks.

| # | Screen | Today’s app |
| --- | --- | --- |
| 1 | Start: the placeholder, Open… | "Drop Files Here" page |
| 2 | Dragging a file in | none |
| 3 | One file: preview, name, format, Convert | Options page / Convert window |
| 4 | The format menu | Format pop-up |
| 5 | Size and extras | Size pop-up and checkboxes |
| 6 | Converting | Progress page / progress panel |
| 7 | Done: Show in Finder, Convert another | Result page |
| 8 | Couldn’t convert | Alert sheet |
| 9 | Files that don’t go together, folders | "Apples and Oranges" |
| 10 | Several files | Count badge |
| 11 | A video | Same page, other options |
| 12 | PDF: choose pages | Pages field |

From Finder, right-click › Convert… opens the same window at screen 3.

## Open in round 1
Every decision has 2 to 5 options. The first option is the recommendation. Together they make the direction "Monolith".

| Group | Decision | Options |
| --- | --- | --- |
| Direction | Direction (sets every decision) | Monolith · Diptych (your sketch) · Pixel · Graph paper · Sentence |
| Layout and window | How the window is laid out | One object in the middle · Input left, output right · The whole window + a bottom bar · One sentence |
| | Window size | 480 × 400 · 440 × 440 · 560 × 400 · 400 × 340 |
| | Title bar | No title · "Isomer" · The step |
| | Where am I in the steps | Nothing · Three dots · Drop · Format · Convert · Three short bars |
| Look | Black and white | OLED #000 · Horion dark · Pure white · Horion Paper |
| | The plate | Black + hairline · Grey fill · Grey fill + hairline |
| | Repeating pattern | Plain plates · Corner marks · Graph paper · Dot grid · Pixel corners |
| | Corners | Horion 7 · 9 · 13 · Tight · Soft · Square |
| | Buttons | Grey fill + faint edge · Grey fill only · Outline only |
| | Typeface | Geist · Geist + mono figures · SF Pro |
| | Text sizes | 15 · 12 · 11 · 17 · 13 · 11 |
| Start | The mark | Arrow into a tray · Isomer mark · Two files · None |
| | The words | "Drop files here" · "Drop a file to convert it" · "Drop anything" |
| | A file over the window | Line turns white · Plate turns white · Plate lifts to grey |
| | Files that don’t go together | Words change · Dashed line + words · Message in the row |
| The file | How the file shows | Preview · Greyscale preview · Type icon · Big letters |
| | Name and type | Name + type · size · Grey extension · Name only · Type only |
| | Several files | Stacked · Side by side · Count badge · List |
| Choosing a format | How you pick | Menu button · Segmented + More · Tiles · Type it |
| | The format menu | With hints · Plain · Grouped · Grid |
| | Size and extras | Options button · Under the file · In the format menu |
| | On / off | Switch · Checkbox · Chip |
| Converting | Convert button | White filled · White + ↩ · Round arrow · Outline |
| | While converting | Plate fills · Thin line · Ring · Big percent · Pixels |
| | Done | New file + check · Before → after · Check + message |
| Motion | Change of step | Crossfade 160 ms · Rise 180 ms · Scale 200 ms · None |

## Round 3 (locked)
Picked: **A popover with a real Apple form** and **Quality as a pop-up: Best, High, Medium, Small**.

Notes, done:
- “only "open"” → the button says Open, no dots.
- “i dont like the blue border … actually just remove it” → no frame while a file is dragged over; only the mark turns blue.
- “i dont like having the menu thing so basically the different bg and it having its own padding inside the menu” → the popover holds the rows directly: no inner box, no title.
- “what i rather care about is resolution, having differentresolutions would be sorta nice” → Resolution comes first and offers Original, 4K, 2K, Full HD, HD, Small, Half, Quarter (images) or 4K, 1440p, 1080p, 720p, 480p, 360p (videos), each with the pixel size it gives. Only sizes smaller than the file are offered.
- “why this blue dot ?” → removed.

### What was open in round 3
You said: “ne die options sind immernoch ugly ngl genrall mach mal nh keliens designr mockup dazu wie man das geiler mahcen könnte”

The options (size, reduce, remove location), scene “Options open”:
- **Options take the window, Done goes back** (recommended): an Apple form (one rounded group, label left, control right; Size is a pop-up, the rest are switches) replaces the file. The file stays small at the top. Bar: Reset, Done.
- A popover with a real Apple form: the same form in a popover over the Options button.
- Small tags under the file, no Options button: “Original size”, “Smaller file”, “No location”; blue when on.
- One line under the file says what happens: “Original size · keeps location · Change…”; Change… opens the popover form.
- Now: a menu with checkmarks (the app today; also the Before view, B).

A blue dot on Options shows that something is not at its default (drawer, popover and menu).

You said: “ich will das mein wo es sinnergibt die quality oder res anpassen kann ykwim? halt nur wo es fr sin ergibt”

Quality, where it changes something:
- **A slider from Smaller to Better** (recommended), with “About 1.2 MB” above it.
- A pop-up: Best, High, Medium, Small (audio names the bit rate).
- Four buttons in a row.

What shows for which format:
| Target | Quality | Size / resolution | On/off |
|---|---|---|---|
| JPEG, HEIC, WebP, AVIF | yes | Original, 4K, Full HD, Half | Remove location |
| PNG | no | yes | Fewer colours, Remove location |
| TIFF | no | yes | Remove location |
| GIF (from image) | no | yes | none |
| MP4, MOV, WebM | yes | Original, 1080p, 720p, 480p | Remove sound |
| GIF (from video) | no | Original, 720p, 480p | none |
| MP3, M4A, Opus | yes (bit rate) | none | none |
| WAV, FLAC, AIFF, PDF, documents | no options; the Options button is dimmed or absent | | |

Fixed without a decision (round 3): the Apple look now matches macOS 26 as the real app draws it (measured): window #1E1E1E dark / #FFFFFF light, controls #2F2F2F / #ECECEC as capsules without shadow, the default button #3478F7, the pop-up without the blue chevron box, window corners 16 px, menus 12 px.

## Locked (rounds 1 and 2)
Nothing is open. Picks as pasted by the user ("Copy my picks", round 2):
- Round 2: Design system **Apple macOS, large controls (28)** · Apple appearance **Like the Mac** · While converting **A stop circle on the preview** · Line above the bottom bar **No line**.
- Round 1: Direction Monolith + changes · Layout **The whole window + a bottom bar** · Window **400 × 340** · Title bar **“Isomer”** · Steps none · Look OLED · Plate black + hairline · Pattern plain · Corners soft · Buttons Horion · Geist · Horion sizes · Start mark **the Isomer mark** · “Drop files here” · File over the window: line and mark light up · Refused: the words in the plate change · Preview · Name + “JPEG image · 2.4 MB” · Several files stacked · Menu button · Format menu with hints · Options button · On/off **checkbox** · Convert filled · Progress plate fills · Done: the new file with a check · Crossfade 160 ms.
- Because the design system is Apple, Apple replaces: look (OLED), corners (soft), buttons (Horion), typeface (Geist), text sizes, the white Convert and the plate fill while converting (replaced by the stop circle).

## Build spec (what the app window looks like)
Values from the mockup with these picks. The mockup wins if this text and it disagree.

Window
- Fixed content size 400 × 340 pt in every step, not resizable. Standard title bar (28) with the title “Isomer”, no toolbar. Appearance follows the Mac (no forced dark or light). System colours only: `windowBackgroundColor`, `labelColor`, `secondaryLabelColor`, `tertiaryLabelColor`, `separatorColor`, `controlAccentColor`. System font (SF Pro).
- Layout: the whole content area above the bar is the drop area (no box, no border, no radius). Under it a bottom bar, 56 high, 16 padding left and right, controls centred vertically, 8 between controls, **no separator line**, same background as the window.
- Text: titles 15 semibold `labelColor`; body 13 regular; secondary text 13 `secondaryLabelColor`; menu hints 11 `secondaryLabelColor`.
- Controls: `controlSize = .large` push buttons (28 high, rounded bezel). One default button (blue, Return) per step.
- Step change: the content of the drop area and the bar crossfade in 160 ms (ease-out). The window and the bar never move or resize.

1 Start
- Middle: the Isomer mark (the app icon’s symbol in one colour, 40 × 40, `tertiaryLabelColor`/secondary), 12 below it “Drop files here” (15 semibold), 2 below “Images, videos, audio, PDFs and documents” (13 secondary). Clicking the area opens the file chooser.
- Bar: left “Or right-click files in Finder” (13 secondary); right push button “Open…”.
- A file over the window: a 1 px `controlAccentColor` line around the drop area (inset to the content edge), the mark turns accent, the words change to “Release to add” and, below, the file name.
- Files that don’t go together / folders: the words change to “Apples and oranges” + the reason (today’s texts) for 2.5 s, the mark dims. Nothing else moves.

2 File loaded (ready)
- Middle: preview 160 × 120 (4:3; video 1.5:1 with its duration in a small dark label bottom right; documents a page preview; audio the waveform), corner radius 6, 0.5 px faint edge. 12 below: file name (15 semibold, one line, truncates in the middle) and 2 below “JPEG image · 2.4 MB” (13 secondary). Several files: up to three previews stacked, each 14 pt right and 6 pt up from the previous, with a thin window-coloured ring between them; the name says “3 images”.
- Bar, left to right: the format pop-up button (NSPopUpButton, min width 96, current format, the standard pop-up chevrons), 8, push button “Options” with the slider icon (`slider.horizontal.3`), flexible space, default button “Convert” (blue, Return; “Convert 3” for three files).
- Format menu: the normal pop-up menu, groups split by separators, each item the format name on the left and a short hint in 11 secondary on the right (“PNG — Lossless, keeps transparency”). Hints as in the mockup (`formats()` in the mockup script).
- Options: a popover (NSPopover, transient) above the button: “Size” label (11 secondary), a segmented control (Original · 4K · Full HD · Half; for video Original · 1080p · 720p · 480p), then checkboxes (“Reduce file size”, “Remove location and camera data”; video: “Remove sound”). 10 padding top and bottom, 12 left and right, 10 between rows. Audio: only “Reduce file size”. PDF and documents: no Options button.
- PDF “Choose pages”: a centred text field (220 wide) under the name in the middle.

3 Converting
- Middle: the same preview, dimmed (brightness about 62 %). In its centre a 44 pt circle: dark translucent fill (black 42 %, blurred), a 3 pt white ring track at 28 % white, a 3 pt white ring that fills clockwise from 12 o’clock with the progress (round caps), and a 12 × 12 white stop square (radius 2.5) in the middle. Clicking the circle stops the conversion. Under the preview: “Sunset.jpg” (15 semibold) and “→ Sunset.webp” (13 secondary).
- Bar: left “Converting… 47 % · about 2 s left” (13 secondary, tabular figures). No Stop button (the circle is the stop).
- No progress value yet (unknown): the ring spins as an indeterminate arc.

4 Done
- Middle: the new file’s preview, with a 20 pt `controlAccentColor` circle and a white check at its top-right corner (7 pt outside the corner, 2 pt window-coloured ring). Under it the new name (15 semibold) and its type and size (13 secondary).
- Bar: left “Saved next to the original” (13 secondary), right push button “Convert another”, 8, default button “Show in Finder”.

5 Couldn’t convert
- Middle: the alert symbol (`exclamationmark.circle`, 32, secondary), “Couldn’t convert Sunset.jpg” (15 semibold), the reason (13 secondary).
- Bar: push button “Choose another format”, default button “Try again”.

Every text in German and English, like the rest of the app (`L(de, en)`).

## Design system (round 1 draft from Horion; superseded by Apple in round 2, kept for the Before switch)
- Surfaces (OLED): window `#000000`, plate `#0F0F10`, buttons `#1A1A1B`, menus `#141415`, selected `#262627`.
- Text: 15 / 500 titles (file name, start words), 12 / 400 body, 12 / 500 buttons, 12 fg3 for types and sizes, 11 menu hints and keys. Colours `#EBEBED` · `#CCCCCE` · `#A8A8AA` · `#4A4A4C`.
- Controls: one white filled primary per step; grey secondary; quiet text buttons for Stop and Convert another; one menu button for the format.
- Heights: title bar 32, controls 30, menu rows 26.
- Radius: 7 rows · 9 buttons · 13 plates and menus.
- Spacing: 4 · 8 · 12 · 16 · 24. Window padding 16, plate-to-row gap 12.
- Motion: step change 160 ms (old content fades out where it was, new fades in; the plate and the row stay), menus 140 ms, hover 120 ms, curve (.22, .61, .36, 1).
- Structure: every screen is one plate and one row; the row has context on the left and the action of the step on the right.

## Replaced
- None yet.

## Fixed without a decision
Round 1:
- None yet.

## Alignment check
Press G (or "Alignment guides" in the picker).
- Green line: a left edge that 3 or more items share.
- Blue line: a shared right edge.
- Red box: an item 1 to 5 px off a shared line, with the offset.

Round 1, with the Monolith picks: Start, One photo, Format menu open, Options open, Converting, Done and Design system show 0 red boxes.
Round 2, Apple dark with the bottom bar layout, 400 × 340: the same scenes show 0 red boxes.
