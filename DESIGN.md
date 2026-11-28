---
name: Paddock
description: A local PHP and Laravel environment for Intel Macs that works the moment it is installed.
colors:
  ground: "#e8e3d9"
  surface: "#f3efe7"
  surface-sunken: "#dbd5c9"
  line: "#c9c1b2"
  line-strong: "#857a68"
  ink: "#2b2014"
  ink-muted: "#5c5041"
  honey: "#d49a1e"
  on-honey: "#2b2014"
  honey-text: "#7a5200"
  pasture: "#2f6659"
  pasture-tint: "#cddfd6"
  night: "#221a12"
  on-night: "#efe6d6"
  on-night-muted: "#b8aa94"
  on-night-honey: "#e2ad3f"
  ground-dark: "#1a1610"
  surface-dark: "#262017"
  surface-sunken-dark: "#120f0a"
  line-dark: "#3a3226"
  line-strong-dark: "#8a7c66"
  ink-dark: "#efe6d6"
  ink-muted-dark: "#b8aa94"
  honey-dark: "#e2ad3f"
  honey-text-dark: "#e6b655"
  pasture-dark: "#7fb8a6"
  pasture-tint-dark: "#17332c"
  night-dark: "#0d0b07"
typography:
  display:
    fontFamily: "Bricolage Grotesque, Avenir Next, system-ui, sans-serif"
    fontSize: "clamp(44px, 7.4vw, 76px)"
    fontWeight: 800
    lineHeight: 0.95
    letterSpacing: "-0.035em"
  headline:
    fontFamily: "Bricolage Grotesque, Avenir Next, system-ui, sans-serif"
    fontSize: "clamp(30px, 4.4vw, 42px)"
    fontWeight: 800
    lineHeight: 1.05
    letterSpacing: "-0.025em"
  title:
    fontFamily: "Bricolage Grotesque, Avenir Next, system-ui, sans-serif"
    fontSize: "26px"
    fontWeight: 800
  body:
    fontFamily: "-apple-system, BlinkMacSystemFont, Helvetica Neue, Segoe UI, system-ui, sans-serif"
    fontSize: "17px"
    fontWeight: 400
    lineHeight: 1.55
  label:
    fontFamily: "-apple-system, BlinkMacSystemFont, Helvetica Neue, Segoe UI, system-ui, sans-serif"
    fontSize: "14px"
    fontWeight: 600
  mono:
    fontFamily: "SF Mono, ui-monospace, Menlo, Consolas, monospace"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.5
rounded:
  xs: "4px"
  md: "10px"
  lg: "12px"
  xl: "18px"
spacing:
  row: "5px"
  panel: "12px"
  window: "20px"
  web-gap: "16px"
  web-gutter: "24px"
  web-section: "56px"
components:
  menu-row:
    textColor: "{colors.ink}"
    rounded: "{rounded.xs}"
    padding: "3px 7px"
  menu-row-hover:
    backgroundColor: "{colors.honey}"
    textColor: "{colors.on-honey}"
    rounded: "{rounded.xs}"
  table-surface:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    rounded: "{rounded.md}"
  button-primary:
    backgroundColor: "{colors.honey}"
    textColor: "{colors.on-honey}"
    typography: "{typography.label}"
    rounded: "{rounded.md}"
    padding: "10px 16px"
  button-quiet:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    typography: "{typography.label}"
    rounded: "{rounded.md}"
    padding: "10px 16px"
  card:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    rounded: "{rounded.xl}"
    padding: "22px"
  install-strip:
    backgroundColor: "{colors.night}"
    textColor: "{colors.on-night}"
    typography: "{typography.mono}"
    rounded: "{rounded.xl}"
    padding: "18px 18px 18px 22px"
---

# Design System: Paddock

> **Out of date since 0.8.0.** This file records the look Paddock had through 0.7.0 ("The Quiet
> Gatekeeper"). The app is being redesigned in the Graphite direction; the colours now in
> `Sources/PaddockApp/Theme.swift` and the contract in `.impeccable/surfaces/sources-paddockapp.md` are
> the authority until this file is rewritten at the end of that redesign. The website in `site/` still
> follows what is written here.

## Overview

**Creative North Star: "The Quiet Gatekeeper"**

Paddock stands at the gate and stays out of the way. It lives in the menu bar,
answers when asked, and never asks back what it could work out itself. The look
follows from that: a small number of warm, steady surfaces, one honey accent,
and controls the Mac already knows how to draw. Nothing on screen performs.

The component philosophy is native and unremarkable. Checkboxes, pop-up
buttons, tables and windows are the system's own, re-toned to Paddock's warm
grounds so they belong to it without behaving differently. A custom shape
appears only where macOS has none, and then it is as plain as the thing beside
it.

There is one system in two registers. The Mac app is flat, dense and native.
Web pages (the website and the device setup page) use the same colours, the
same headline face and the same plain voice, with more room: very large
headlines, rounder cards, a dark install strip and a single soft shadow under
screenshots.

Paddock is not stock white macOS with the default blue accent. It is not an
Electron dashboard of sidebars, cards and gradients in a window. It is not a
glossy developer brand of neon, glass and glow. It is not playful or
mascot-led.

**Key Characteristics:**

- Warm paper-toned grounds and brown-black ink, in light and dark.
- Honey is the only accent; pasture green means running, secured, checked.
- Hairline edges carry structure. The app has no shadows.
- System controls first; custom shapes only where the system has none.
- One headline face, used for headings only.

## Colors

A warm, low-chroma palette: paper grounds, brown-black ink, one honey accent
and one green for state. Every colour has a light and a dark value, and the
names are the ones in `Sources/PaddockApp/Theme.swift` and `site/index.html`.

### Primary

- **Honey** (`honey`, `honey-dark`): the brand colour, used as a fill only: the
  hovered menu row, the primary web button, the blocked status dot.
- **On Honey** (`on-honey`): text on honey fills. The same dark ink in both
  appearances.
- **Honey Text** (`honey-text`, `honey-text-dark`): honey as text and as the
  edge of honey shapes: links, site names in tables, tinted controls, focus
  rings on the web.

### Secondary

- **Pasture** (`pasture`, `pasture-dark`): running, secured, checked. The
  running dot, checkbox tint, the "live" dot on the website.
- **Pasture Tint** (`pasture-tint`, `pasture-tint-dark`): the halo round the
  running dot.

### Neutral

- **Ground** (`ground`, `ground-dark`): window and page background.
- **Surface** (`surface`, `surface-dark`): raised panels: the menu, table
  bodies, text wells, web cards.
- **Surface Sunken** (`surface-sunken`, `surface-sunken-dark`): recessed areas
  on web pages.
- **Line** (`line`, `line-dark`): decorative hairlines and panel edges.
- **Line Strong** (`line-strong`, `line-strong-dark`): control edges and the
  stopped status ring.
- **Ink** (`ink`, `ink-dark`): primary text.
- **Ink Muted** (`ink-muted`, `ink-muted-dark`): captions, details and the
  quiet error line.
- **Night** (`night`, `night-dark`) with **On Night**, **On Night Muted** and
  **On Night Honey**: the dark strip on web pages that holds the install
  command, and its text.

### Named Rules

**The Fill-Only Rule.** Honey is a fill. Honey as text or as an edge is always
Honey Text, which is the darker value in light appearance and the lighter one
in dark.

**The One Accent Rule.** Honey is the only accent. Pasture is a state, not a
second brand colour: it says something is running, secured or checked, and
appears nowhere else.

**The Shape-And-Colour Rule.** State never rests on colour alone. Running is a
filled green dot with a halo, blocked is a honey dot with a ring, stopped is an
empty ring.

## Typography

**Display Font:** Bricolage Grotesque (with Avenir Next, system-ui)
**Body Font:** the system font (San Francisco on the Mac)
**Label/Mono Font:** SF Mono (with ui-monospace, Menlo)

**Character:** one heavy, characterful headline face against the system's own
text face. The headline says "Paddock"; everything you read or operate stays in
the font the Mac uses everywhere else.

### Hierarchy

- **Display** (800, `clamp(44px, 7.4vw, 76px)`, line-height 0.95, tracking
  -0.035em): the one headline of a web page.
- **Headline** (800, `clamp(30px, 4.4vw, 42px)`, line-height 1.05, tracking
  -0.025em): section headings on web pages.
- **Title** (800, 26px): the product name in the app's About window. Headings
  in the app are drawn with `Theme.heading(size)`, which sets the face's
  weight to 800 and its optical size to the point size.
- **Body** (400, 17px, line-height 1.55 on the web): running text. In the app,
  body text, menus, tables and controls use the system's text styles
  (`.body`, `.headline`, `.caption`) unchanged.
- **Label** (600, 14px on the web): buttons, navigation, the eyebrow line.
  In the app, small secondary text is `.caption` in Ink Muted.
- **Mono** (SF Mono, 14px on the web): commands, paths and task lines. In the
  app, the system's monospaced design at caption or body size.

### Named Rules

**The Headings-Only Rule.** Bricolage Grotesque is for headings. Menus, tables,
body text and controls keep the system font.

## Layout

The app is a set of fixed-size native windows. The menu is 280 points wide,
with rows inset 5 points and padded 3 by 7, and hairline dividers inset 12.
Settings tabs pad their content 20 points and stack sections 12 apart; panels
and table cells pad 12. Sheets are 360 or 560 points wide. Content is dense and
left-aligned: a short line of text above a table, a caption below it.

Web pages sit in a single centred column, 1040px at most, with 24px gutters.
Sections are separated by a hairline and 56px of padding. The hero is two
columns (text 1.25, screenshot 0.75) and collapses to one below 860px; three-up
grids go to two columns at 860px and one at 560px, with 16px gaps.

## Elevation & Depth

The app is flat. Depth is tonal: Surface panels sit on Ground and are edged
with a one-point Line hairline. No shadows are drawn by Paddock; the only
shadows on screen are the ones macOS gives its own windows and menus.

Web pages add exactly one shadow, under screenshots of the app, so a picture of
a window reads as a window.

### Shadow Vocabulary

- **Screenshot** (`box-shadow: 0 12px 32px rgba(43, 32, 20, 0.18), 0 2px 6px rgba(43, 32, 20, 0.1)`;
  in dark, `0 12px 32px rgba(0, 0, 0, 0.6), 0 2px 6px rgba(0, 0, 0, 0.4)`):
  under app screenshots on web pages only.

### Named Rules

**The Hairline Rule.** In the app, an edge is a one-point Line stroke. A panel
that needs to stand apart gets a Surface fill and a hairline, never a shadow.

## Shapes

Gently rounded, never pill-shaped. The app uses two radii: 4 points for the
highlight behind a hovered menu row, and 10 points for panels, table surfaces
and text wells. Web pages use 10px for buttons, 12px for screenshots and 18px
for cards and the install strip. Panels are clipped to their radius and
stroked with the hairline along the same shape. Status marks are circles: an
8-point dot, with a 14-point halo when running.

## Components

Native and unremarkable: the system's controls, re-toned.

### Menu

- **Shape:** a 280-point column of full-width rows; highlight rounded 4 points.
- **Row:** Ink text in the system font, padded 3 by 7 inside a 5-point inset.
  A row that opens a submenu ends in a small chevron.
- **Hover / Pressed:** the row fills with Honey and its text turns On Honey.
- **Disabled:** Ink Muted at 60% opacity, no highlight.
- **Status line:** the first row is a status dot and one word ("Running").
- **Dividers:** a one-point Line rule, inset 12, between groups.

### Tables

- **Style:** the system table on a Surface fill, clipped to 10 points and
  stroked with Line, in place of the system's white. Alternating row stripes
  are switched off where macOS allows it.
- **Cells:** site names are links in Honey Text; checkboxes and pop-up buttons
  are the system's, tinted Honey Text and Pasture.
- **Captions:** small Ink Muted text under a table, three lines at most.

### Buttons

- **In the app:** system buttons. Link-style buttons (`.link`) for secondary
  actions beside a heading; borderless symbol buttons inside table rows.
- **On web pages, primary:** Honey fill, On Honey text, Honey Text edge,
  rounded 10px, padded 10 by 16, weight 600. Hover brightens the fill slightly
  over 120ms.
- **On web pages, quiet:** Surface fill, Line Strong edge, Ink text; same shape.

### Cards / Containers

- **App panels:** Surface fill, 10-point corners, Line hairline, 12-point
  padding. No shadow.
- **Web cards:** Surface fill, 18px corners, Line hairline, 22px padding. No
  shadow.

### Install strip (web)

A Night panel, rounded 18px, holding one command in SF Mono with a honey prompt
character and a copy button. The command scrolls sideways on narrow screens
and never wraps.

### Status dot

Eight points across. Running: Pasture fill with a Pasture Tint halo. Blocked:
Honey fill with a two-point Honey Text ring. Stopped: an empty two-point Line
Strong ring.

### Error line

One line of Ink Muted text at the foot of a window or menu, saying what
happened and the command that fixes it. No red, no icon, no alert box.

## Do's and Don'ts

### Do:

- **Do** use the system's own controls and re-tone them with the palette.
- **Do** put content on Surface with a one-point Line hairline and 10-point
  corners when it needs a panel in the app.
- **Do** keep Honey for fills and Honey Text for honey-coloured text and edges.
- **Do** show state with shape as well as colour, as the status dot does.
- **Do** give every colour its light and dark value; every screen follows the
  system appearance.
- **Do** set headings in Bricolage Grotesque at weight 800 and leave everything
  else in the system font.
- **Do** let web pages use the larger register: display-size headlines, 18px
  cards, the Night install strip, the one screenshot shadow.

### Don't:

- **Don't** ship stock white macOS panels or the default blue accent.
- **Don't** build an Electron-style dashboard: no sidebars of cards, no
  gradients, no custom controls that ignore the system.
- **Don't** use neon gradients, glass, glow or dark-mode-only styling.
- **Don't** add illustrations, mascots, emoji or jokey copy.
- **Don't** draw shadows in the app.
- **Don't** use Bricolage Grotesque for menus, tables, body text or controls.
- **Don't** use Pasture as decoration; it means running, secured or checked.
- **Don't** signal an error with red or an alert when a quiet line that names
  the fix will do.
