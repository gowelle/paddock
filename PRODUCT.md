# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

The native surface is a macOS app (SwiftUI, macOS 13 or later), not an iPhone
app: a menu-bar menu and, since 0.8.0, one main window whose source list holds
every area (Overview, Sites, Services, Tasks, Mail, Logs, Dumps, Databases,
Devices, Doctor, Settings). The older separate windows still open from the
menu until they are retired. Apple-native conventions apply to it. Two web surfaces are
secondary: the website in `site/` and the device setup page the app serves to
phones and tablets on the local network.

## Users

PHP and Laravel developers who work on an Intel Mac. They want a local
environment that serves their projects the moment it is installed, and they
are doing their daily development work: opening sites, switching PHP versions,
running services, reading mail, logs and dumps, and checking a site on a phone.

This is the audience, confirmed by the owner on 2026-11-28. Apple Silicon
users are not an audience today.

## Product Purpose

Paddock is a complete local PHP and Laravel environment for Intel Macs. Install
it, open it, enter a password once, and any folder in a parked directory is
served at `<folder>.test`, over trusted HTTPS when wanted.

It exists because the owner's Intel Mac was left behind by the tools he relied
on, so he built its local PHP environment himself. The README's promise is the
measure of success: it works the moment it is installed.

## Positioning

A menu-bar app, a background daemon and a `paddock` command-line tool that
share one Swift core, with Caddy, Composer, the request router and Paddock's
own static PHP builds inside the app. The first launch works offline and
nothing else has to be installed: no Homebrew, no MacPorts.

It is built for Intel Macs specifically, and it never asks a question it could
answer itself.

## Operating Context

- The developer's own Mac, during ordinary development. Paddock runs in the
  background and starts at login; the menu-bar app is a window onto it and can
  stay closed.
- Three ways in that do the same things: the menu-bar app, the `paddock`
  command line, and an MCP server for AI coding agents.
- Projects live in a parked folder or are linked one by one. A project may
  carry a `paddock.json` naming its own background tasks, which run only with
  the developer's approval.
- A second device on the same Wi-Fi network (a phone, tablet or second
  computer) can open sites the developer chose to share, after a one-time setup
  from a page Paddock serves.
- Updates arrive through the app's own updater.

## Capabilities and Constraints

Confirmed from the repository:

- Sites at `<folder>.test`, trusted local HTTPS, PHP versions side by side with
  a per-site pin, Xdebug per PHP version, `php` and `composer` that follow the
  current project.
- One-action services: PostgreSQL, MySQL, Redis (Valkey), Meilisearch,
  S3-compatible object storage and a local mail catcher, each with the `.env`
  lines a Laravel app needs.
- Windows for Mail, Logs, Dumps and Databases, and a Doctor that walks the path
  to a site and names the command that fixes each failure.
- Sites shared with other devices on the network at their own `.test`
  addresses, off by default, with hot reload for a Laravel site's Vite dev
  server.
- Intel Macs (x86_64) on macOS 13 or later only.
- Nothing of Paddock's runs as root after install. Ports 80 and 443 and every
  service stay on this Mac; sharing is opt-in per site.
- Proprietary software. The source is public for transparency and is not open
  source.
- Views hold no logic: behaviour lives in the shared core with tests.

Terminology in use: site, parked folder, linked site, secure (a site), service,
site task, dumps, Doctor, share (a site on the network), device setup.

## Brand Commitments

- The name is Paddock. The app icon is a paddock gate on a gold tile
  (`Resources/AppIcon.svg`, `Resources/AppIcon.icns`).
- The app has no display typeface since the 0.8.0 redesign: every heading is the
  system font. Bricolage Grotesque (`Resources/fonts/`) remains the website's
  headline face until the website is redesigned.
- The app's colours are defined once, in `Sources/PaddockApp/Theme.swift`, and
  follow light and dark appearance. New screens use it.
- Voice: plain words. Interface text and messages say what happened and name
  the command that fixes it. Confirmed as binding by the owner.

## Evidence on Hand

- Screenshots of the real app in light and dark: `docs/images/` (menu, Settings
  tabs, Mail, Logs, Dumps, Databases, Doctor).
- The website: `site/index.html`, with `site/social-preview.png`.
- Release notes for every version: `docs/releases/`.
- Design notes for each feature: `docs/superpowers/specs/`.
- The owner's article on why Paddock exists, linked from the README.
- A full README covering every feature and command.

Not on hand, and not to be invented: testimonials, customer names, usage
numbers beyond the public download badge, benchmarks, pricing.

## Product Principles

The three the owner confirmed as durable on 2026-11-28:

1. **Never ask what Paddock can answer.** Nothing asks the developer a question
   Paddock could answer itself, and there are no configuration forms.
2. **Works offline, with nothing else to install.** Everything a first launch
   needs is inside the app.
3. **Plain words everywhere.** Say what happened, and name the fix.

## Accessibility & Inclusion

No product-specific standard has been set. Existing practice in the app:
controls carry accessibility labels and help text, and every screen follows
light and dark appearance.
