---
name: Paddock
description: A local PHP and Laravel environment for Intel Macs that works the moment it is installed.
colors:
  ground: "#eceef2"
  surface: "#ffffff"
  line: "#c6ccd5"
  line-strong: "#8d95a2"
  ink: "#1f2329"
  ink-muted: "#5f6876"
  accent: "#2f6fd0"
  on-accent: "#ffffff"
  accent-text: "#1f4fa3"
  ok: "#2e8540"
  ok-tint: "#cfe6d4"
  ok-mark: "#2e8540"
  bad: "#c9372c"
  bad-text: "#c9372c"
  idle: "#6b7480"
  surface-sunken: "#e1e4ea"
  night: "#1f2329"
  on-night: "#e8ebf0"
  on-night-muted: "#a3acb9"
  on-night-accent: "#8ab6ff"
  ground-dark: "#1e2126"
  surface-dark: "#2a2e35"
  line-dark: "#3d434c"
  line-strong-dark: "#7c8593"
  ink-dark: "#e8ebf0"
  ink-muted-dark: "#a3acb9"
  accent-dark: "#356fd0"
  accent-text-dark: "#8ab6ff"
  ok-dark: "#2e8540"
  ok-tint-dark: "#1e3b26"
  ok-mark-dark: "#4cb964"
  bad-dark: "#d0463b"
  bad-text-dark: "#f0776c"
  idle-dark: "#5f6876"
  surface-sunken-dark: "#16181c"
  night-dark: "#121418"
typography:
  display:
    fontFamily: "-apple-system, BlinkMacSystemFont, Helvetica Neue, Segoe UI, system-ui, sans-serif"
    fontSize: "clamp(40px, 6.4vw, 64px)"
    fontWeight: 700
    lineHeight: 1
    letterSpacing: "-0.03em"
  headline:
    fontFamily: "-apple-system, BlinkMacSystemFont, Helvetica Neue, Segoe UI, system-ui, sans-serif"
    fontSize: "clamp(30px, 4.4vw, 42px)"
    fontWeight: 700
    lineHeight: 1.05
    letterSpacing: "-0.025em"
  title:
    fontFamily: "-apple-system, BlinkMacSystemFont, system-ui, sans-serif"
    fontSize: "22px"
    fontWeight: 700
  body:
    fontFamily: "-apple-system, BlinkMacSystemFont, system-ui, sans-serif"
    fontSize: "13px"
    fontWeight: 400
  body-web:
    fontFamily: "-apple-system, BlinkMacSystemFont, Helvetica Neue, Segoe UI, system-ui, sans-serif"
    fontSize: "17px"
    fontWeight: 400
    lineHeight: 1.55
  label:
    fontFamily: "-apple-system, BlinkMacSystemFont, system-ui, sans-serif"
    fontSize: "11px"
    fontWeight: 600
  lozenge:
    fontFamily: "-apple-system, BlinkMacSystemFont, system-ui, sans-serif"
    fontSize: "11px"
    fontWeight: 700
  mono:
    fontFamily: "SF Mono, ui-monospace, Menlo, Consolas, monospace"
    fontSize: "12px"
    fontWeight: 400
rounded:
  mark: "1.5px"
  panel: "4px"
  web: "6px"
  pill: "999px"
spacing:
  lozenge-gap: "8px"
  row: "9px"
  row-inset: "14px"
  panel: "14px"
  area: "20px"
  web-gap: "16px"
  web-gutter: "24px"
  web-section: "56px"
components:
  status-lozenge-running:
    backgroundColor: "{colors.ok}"
    textColor: "{colors.on-accent}"
    typography: "{typography.lozenge}"
    rounded: "{rounded.pill}"
    padding: "3.5px 11px"
  status-lozenge-broken:
    backgroundColor: "{colors.bad}"
    textColor: "{colors.on-accent}"
    typography: "{typography.lozenge}"
    rounded: "{rounded.pill}"
    padding: "3.5px 11px"
  status-lozenge-stopped:
    backgroundColor: "{colors.idle}"
    textColor: "{colors.on-accent}"
    typography: "{typography.lozenge}"
    rounded: "{rounded.pill}"
    padding: "3.5px 11px"
  running-bar:
    backgroundColor: "{colors.surface}"
    rounded: "{rounded.pill}"
    height: "12px"
  panel:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    rounded: "{rounded.panel}"
    padding: "14px"
  panel-row:
    textColor: "{colors.ink}"
    typography: "{typography.body}"
    padding: "9px 14px"
  master-row:
    textColor: "{colors.ink}"
    typography: "{typography.body}"
    padding: "7px 10px"
  master-row-selected:
    backgroundColor: "{colors.accent}"
    textColor: "{colors.on-accent}"
  menu-row:
    textColor: "{colors.ink}"
    typography: "{typography.body}"
    rounded: "{rounded.panel}"
    padding: "3px 7px"
  menu-row-hover:
    backgroundColor: "{colors.accent}"
    textColor: "{colors.on-accent}"
    rounded: "{rounded.panel}"
  code-block:
    backgroundColor: "{colors.ground}"
    textColor: "{colors.ink}"
    typography: "{typography.mono}"
    rounded: "{rounded.panel}"
    padding: "10px"
  button-primary:
    backgroundColor: "{colors.accent}"
    textColor: "{colors.on-accent}"
    rounded: "{rounded.web}"
    padding: "10px 16px"
  card:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    rounded: "{rounded.web}"
    padding: "22px"
  install-strip:
    backgroundColor: "{colors.night}"
    textColor: "{colors.on-night}"
    rounded: "{rounded.web}"
    padding: "18px 18px 18px 22px"
---

# Design System: Paddock

## Overview

**Creative North Star: "Graphite"**

Paddock is one window. A source list on the left names every area (Overview, Sites, Services, Tasks, Mail, Logs, Dumps, Databases, Devices, Doctor, Settings) and the chosen area fills the rest. The window is drawn like a Mac utility: a cool grey ground, white panels and tables edged and ruled in grey hairlines, one blue for selection and links, and the system font throughout. A slim menu in the menu bar opens the window and starts or stops Paddock. Graphite replaces the look Paddock had through 0.7.0.

Controls are the system's own: buttons, checkboxes, switches, pop-up buttons, segmented controls, tables and the source list. Paddock draws its own shape only where macOS has none: the status lozenge, the running bar, the status dot, and the hairline panel.

State is the thing the window exists to show, so it is drawn twice each time. A lozenge carries a colour and, when the state is not simply running, a mark and a word. A dot carries a colour and a shape. The running bar is repeated as a sentence under it.

The website and the device setup page use the same palette and the same system font, with larger type and more room.

**Key Characteristics:**

- One window; every area has a row in the source list.
- White hairline panels on a cool grey ground, in light; lifted graphite panels on a darker ground, in dark.
- One blue: a fill for the selected row and the primary web button, a darker or lighter text value for links.
- Green, red and grey mean running, needs attention and stopped. Each comes with a shape or a word.
- The system font everywhere. No display face.
- The app draws no shadows.

## Colors

A cool, low-chroma grey palette with one blue and three state colours. Every colour has a light and a dark value; the app's are defined once in `Sources/PaddockApp/Theme.swift` and follow the system appearance. The token names below are the frontmatter keys; a dark value is the same key with `-dark`.

### Primary

- **Accent** (`accent`): the one blue, used as a fill. The selected row in a list beside a detail pane, the hovered menu row, the unread dot in Mail, the primary button and the step numbers on web pages.
- **On Accent** (`on-accent`): text on accent fills and on status lozenges. White in both appearances.
- **Accent Text** (`accent-text`): the blue as text. Links, site addresses in the Sites table, the "All N sites" row, tinted controls, the focus ring on the website.

### Secondary

- **OK** (`ok`): the green lozenge and the green part of the running bar. Dark enough to carry white text, and the same value in both appearances. Also the tint of the Secure checkbox in Sites and the Xdebug checkbox in PHP.
- **OK Mark** (`ok-mark`): green as a small mark: the running dot, and "Everything checks out." in Doctor. Brighter in dark.
- **OK Tint** (`ok-tint`): the halo round the running dot.

### Tertiary

- **Bad** (`bad`): the red lozenge and the red part of the running bar.
- **Bad Text** (`bad-text`): red as text or as a small mark: the square dot, "queue crashed" beside a site, a task's exit message, the problem mark in Logs. Brighter in dark.

### Neutral

- **Ground** (`ground`): the content background of every area, the About window, and both web pages. Also the fill of a code block, so it reads as a well inside a white panel.
- **Surface** (`surface`): panels, tables, list columns, text wells and the menu. White in light, a lifted graphite in dark.
- **Line** (`line`): the hairline round a panel and between its rows; menu dividers.
- **Line Strong** (`line-strong`): the stopped dot's ring, the "Shared" tag's outline, and the small chevron that says a row goes somewhere.
- **Ink** (`ink`): primary text.
- **Ink Muted** (`ink-muted`): summaries, captions, section labels, field names, and the error line.
- **Idle** (`idle`): the grey lozenge for something stopped by choice.
- **Surface Sunken** (`surface-sunken`): web pages only. The background of inline code in cards, steps and answers.
- **Night** (`night`) with **On Night**, **On Night Muted** and **On Night Accent**: the website only. The dark strip that holds the install command; On Night Accent is its `$` prompt.

The source list is not in this palette. It is the system's sidebar with the system's own colours and material, so its labels stay readable in every state of the window.

### Named Rules

**The One Blue Rule.** There is one blue. It is a fill (Accent) behind the selected row, the hovered menu row and the primary web button, and it is text (Accent Text) for links and tinted controls. Accent Text is the darker value in light and the lighter one in dark.

**The Shape-And-Colour Rule.** State never rests on colour alone. A running dot is a filled circle with a halo, a blocked dot is a square, a stopped dot is an empty ring. A lozenge that is not simply running carries a mark (an exclamation mark, a pause sign) and says its state in words.

**The State Colours Rule.** As a fill, green means running, red means needs attention and grey means stopped. A lozenge or bar segment in one of these colours is always a statement about something Paddock runs.

## Typography

**Display Font:** the system font (San Francisco on the Mac; `-apple-system` with `system-ui` fallbacks on the web)
**Body Font:** the same
**Label/Mono Font:** the system's monospaced design in the app; SF Mono (with `ui-monospace`, Menlo, Consolas) on the web

**Character:** one family at a few sizes and weights. Headings are the same font as everything else, made bold; nothing on screen is set in a face the Mac does not already use.

### Hierarchy

In the app:

- **Title** (bold, 22pt): the name of an area, in its header. Drawn with `Theme.heading(22)`. The same function at 15 to 17pt titles the chosen item in a detail pane (a service, a site's tasks, a message, a table), and at 26pt the product name in About.
- **Body** (regular, 13pt): the system's body style, unchanged, for rows, values, menus and controls. A name that leads a row is medium or semibold.
- **Label** (semibold, 11pt, Ink Muted): the heading of a group in a detail pane and of a settings panel. The headings above the Overview's and Devices' panels are the same style at 12pt.
- **Caption** (the system's `.caption`, Ink Muted): the second line of a list row, the sentence under the running bar, notes under a table.
- **Lozenge** (bold, 11pt, On Accent): the text in a status lozenge.
- **Mono** (the system's monospaced design at 12pt, caption or body size): addresses, ports, commands, `.env` lines, log lines, message source.

On web pages:

- **Display** (700, `clamp(40px, 6.4vw, 64px)`, line-height 1, tracking -0.03em): the one headline of the website.
- **Headline** (700, `clamp(30px, 4.4vw, 42px)`, line-height 1.05, tracking -0.025em): section headings on the website. Card and question headings are 700 at 18 to 19px.
- **Body** (400, 17px, line-height 1.55; 16px below 560px): running text. The device setup page uses 17px at line-height 1.5 with a 1.5rem bold heading.
- **Mono** (SF Mono, 14px, line-height 1.5): the install command and inline code.

### Named Rules

**The System Font Rule.** Every heading, label and control is the system font. Size and weight make the hierarchy; a second typeface does not.

## Layout

The window opens at 1100 by 660 points and is never smaller than 1080 by 600. The source list is 212 points wide (190 to 220). Its rows are in four groups: Overview, Sites, Services and Tasks; then "Tools" (Mail, Logs, Dumps, Databases); then "Reach" (Devices, Doctor); then Settings alone. A row shows a count when something in its area needs a look. The toolbar holds the title, the status line as its subtitle, "Check a Site…" and Stop or Start.

Seven areas (Overview, Sites, Services, Tasks, Devices, Doctor, Settings) pad their content 20 points and open with the same header: the area's name, one muted line about what is in it, and the area's own control at the trailing edge, in a row 30 points high. Mail, Logs, Dumps and Databases fill the area edge to edge with their own search and filter bars.

Below the header there are three arrangements:

- **Overview:** lozenges that wrap, 8 points apart; the running bar; then the Sites panel beside a narrower Services panel (22 points between, Services 260 to 340 wide), and a Tasks panel under them. Content stops at 980 points wide.
- **List and detail** (Services, Tasks): a 270-point list column on a panel, and the chosen item's detail beside it.
- **Table or panels** (Sites, Settings, Devices): one table that fills the area, or a column of titled panels. Settings panels stop at 640 points wide.

Rows inside a panel pad 14 points at the sides and 9 above and below, with a hairline between rows. Panels pad 14 to 16 points. In a detail pane, field names sit in a 130-point column with values beside them.

The menu is 280 points wide: a status line, then rows inset 5 points and padded 7 by 3, with hairline dividers inset 12 between groups.

The website sits in one centred column, 1040px at most, with 24px gutters (16px below 560px). Sections are separated by a hairline and 56px of padding. Three-up grids go to two columns at 860px and one at 560px, with 16px gaps. The device setup page is one column, 36rem at most, made for a phone.

## Elevation & Depth

The app is flat. Depth is tonal: a Surface panel on Ground, edged with a one-point Line hairline. Paddock draws no shadows, blurs or gradients; the only ones on screen are those macOS gives its own windows, menus, controls and sidebar.

The website adds one soft shadow, under screenshots of the app, so a picture of a window reads as a window. The device setup page has none.

### Shadow Vocabulary

- **Screenshot** (`box-shadow: 0 14px 34px rgba(31, 35, 41, 0.16), 0 2px 6px rgba(31, 35, 41, 0.1)`; in dark, `0 14px 34px rgba(0, 0, 0, 0.55), 0 2px 6px rgba(0, 0, 0, 0.4)`): under app screenshots on the website only.

### Named Rules

**The Hairline Rule.** A panel is a Surface fill, 4-point corners and a one-point Line stroke. Rows inside it are divided by the same hairline. Nothing in the app is lifted with a shadow.

## Shapes

Nearly square. Panels, tables, list columns and code blocks have 4-point corners (`Theme.panelRadius`), clipped and stroked along the same shape. The fill behind a hovered menu row or a selected list row is rounded 4 points (5 in the Services and Tasks lists). On the website, cards, buttons and the install strip are rounded 6px and the setup page's boxes 4px.

Only state is fully round. A lozenge and the running bar are capsules. Status marks are 8 points across in a 14-point space: a circle with a 14-point halo for running, a square with 1.5-point corners for blocked, a ring with a 2-point stroke for stopped.

## Components

The system's controls, plus four shapes of Paddock's own.

### Status lozenge

- **Shape:** a capsule, padded 11 by 3.5 points.
- **Colour:** OK when running, Bad when something needs attention, Idle when stopped. Text is On Accent, bold, 11pt.
- **Mark:** none when running; a small exclamation mark when broken; a pause sign when stopped. The label says the rest ("shop.test · queue crashed").
- **Order:** what needs a look comes first.
- **On the website:** the same pills as a row under the headline, each with a dot, a square or a ring before its text.

### Running bar

A capsule 12 points high on Surface with a Line edge. Green from the left for what is running, red after it for what needs attention, the rest empty. One caption line under it says the same in words ("9 of 11 running · 1 needs attention · 1 stopped").

### Status dot

`StatusDot`, in front of a status line, a table row, a list row and a detail title. Running: OK Mark with an OK Tint halo. Blocked: a Bad Text square. Stopped: an empty Line Strong ring.

### Panels and tables

- **Panel:** Surface fill, 4-point corners, Line hairline, no shadow. `SettingsPanel` adds a Label-style title above it and pads 14 points.
- **Rows:** padded 14 by 9, divided by a hairline. On the Overview a row is one button that opens its area and ends in a small Line Strong chevron, or in a small system button when the fix can be done in place ("Restart").
- **System tables:** drawn with `tableSurface()`: the system table on Surface with the same corners and hairline, and row stripes switched off where macOS allows.
- **Empty:** `EmptyArea` is one centred muted line that says why there is nothing, with the button that fixes it.

### List and detail

- **List column:** `MasterColumn`, 270 points wide, on a panel.
- **Row:** `MasterRow`: a status dot, the name in medium weight, a caption line under it, and a short fact in mono at the trailing edge (a port).
- **Selected:** the row fills with Accent and all its text turns On Accent.
- **Detail:** groups under a Label-style heading (`DetailSection`); name and value pairs with names in Ink Muted (`DetailField`); a `CodeBlock` for text to copy exactly: mono 12pt on a Ground fill with a Line edge, padded 10; a borderless copy button (`CopyButton`) beside a value.

### Area header

`AreaHeader`: the area's name (bold 22pt), a muted one-line summary that truncates in the middle, and the area's control at the trailing edge. Always 30 points high, so content below does not shift between areas.

### Buttons and controls

- **In the app:** system buttons, small inside rows. A switch turns a feature on or off; a checkbox ticks a row in a table; a segmented control chooses between two views of one thing (General and PHP, HTML, Text and Source). Link-style buttons in Accent Text sit beside a value ("Show in Finder").
- **On the website:** Accent fill, On Accent text, an Accent Text edge, rounded 6px, padded 10 by 16, weight 600. Hover brightens the fill slightly over 120ms, only when motion is allowed.

### Menu

- **Shape:** a 280-point column on Surface.
- **Status line:** a status dot and the status in words ("Running"). When Paddock is blocked, what holds the ports and a small button that fixes it.
- **Row:** Ink text, padded 7 by 3 inside a 5-point inset. Sites and PHP end in a chevron and open a native submenu.
- **Hover / Pressed:** the row fills with Accent, rounded 4 points, and its text turns On Accent.
- **Disabled:** Ink Muted at 60% opacity, no highlight.
- **Rows:** Open Paddock, Sites, PHP, Mail when the mail catcher is added, Stop or Start Paddock, Settings…, About Paddock, Check for Updates…, Quit.

### Error line

One caption line of Ink Muted text at the foot of an area or the menu, saying what happened and the command that fixes it. No icon and no alert box. What is wrong with one site, service or task is said beside it in Bad Text.

### Web cards and install strip

- **Card:** Surface fill, Line hairline, 6px corners, 22px padding, no shadow. Steps are the same box with a numbered Accent circle.
- **Install strip:** a Night panel, rounded 6px, holding one command in mono with an On Night Accent prompt and a copy button. The command scrolls sideways and never wraps.

### Device setup page

One column for a phone. Each step is a Surface box with a Line hairline, 4px corners and a numbered Accent circle. Shared sites are a Surface list with a Line hairline, of links in Accent Text. The proxy address sits in a Ground well with a Line edge, in mono, selected whole with one tap.

## Do's and Don'ts

### Do:

- **Do** use the system's own controls, and the system's source list as it comes.
- **Do** put content on a Surface panel with 4-point corners and a one-point Line hairline, on Ground.
- **Do** give a new area a row in the source list and, when it is not edge to edge, the shared area header.
- **Do** show state with a shape or a word as well as a colour: the lozenge, the status dot, the sentence under the running bar.
- **Do** use Accent for the selected row and Accent Text for links.
- **Do** take every colour from `Theme.swift`, so it has its light and dark value.
- **Do** set headings with `Theme.heading(size)`: the system font, bold.
- **Do** say what happened in plain words and name the fix.

### Don't:

- **Don't** draw shadows, blurs or gradients in the app.
- **Don't** add a display typeface or a second font family.
- **Don't** put Paddock's colours on source list rows; the system draws them for every state of the window.
- **Don't** add a second accent colour.
- **Don't** fill a lozenge or a bar with green, red or grey for anything other than state.
- **Don't** show state by colour alone.
- **Don't** open another window for a feature; it gets an area.
- **Don't** raise an alert or an icon for an error that one quiet line can explain.
