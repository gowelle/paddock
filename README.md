<p align="center">
  <img src="Resources/AppIcon.svg" width="128" height="128" alt="Paddock app icon: a white paddock gate on a blue tile">
</p>

<h1 align="center">Paddock</h1>

<p align="center">
  <strong>A local PHP and Laravel environment for Intel Macs that works the moment it is installed.</strong>
</p>

<p align="center">
  <a href="https://github.com/gowelle/paddock/releases/latest"><img src="https://img.shields.io/github/v/release/gowelle/paddock?label=release&color=d49a1e" alt="Latest release"></a>
  <a href="https://github.com/gowelle/paddock/releases"><img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fgowelle%2Fpaddock%2Fbadges%2Fdownloads.json" alt="Downloads"></a>
  <a href="https://github.com/gowelle/paddock/actions/workflows/tests.yml"><img src="https://github.com/gowelle/paddock/actions/workflows/tests.yml/badge.svg?branch=main" alt="Tests"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B%20%C2%B7%20Intel-2f6659" alt="macOS 13 or later, Intel">
  <img src="https://img.shields.io/badge/PHP-8.4%20%C2%B7%208.5-777bb4" alt="PHP 8.4 and 8.5">
  <img src="https://img.shields.io/badge/Swift-6-f05138" alt="Swift 6">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-proprietary-5c5041" alt="Licence: proprietary"></a>
</p>

<p align="center">
  <a href="https://gowelle.github.io/paddock/">Website</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="#what-you-get">What you get</a> ·
  <a href="#the-paddock-cli">CLI</a> ·
  <a href="#services">Services</a> ·
  <a href="#mail">Mail</a> ·
  <a href="#site-tasks-and-paddockjson">Site tasks</a> ·
  <a href="#using-paddock-from-an-ai-agent">AI agents</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#building-from-source">Build</a>
</p>

---

Paddock is a complete local PHP and Laravel environment for Intel Macs:
install it, open it, enter your password once, and any folder in a parked
directory is served at
`<folder>.test`, over trusted HTTPS when you want it.

Why it exists and how it is built:
[My Intel Mac was left behind, so I built its local PHP environment myself](https://medium.com/@chiefmfalme/my-intel-mac-was-left-behind-so-i-built-its-local-php-environment-myself-b7d1d0c562ab).

It is a menu-bar app, a background daemon and a `paddock` command-line tool
that share one Swift core. Caddy, Composer, Valet's request router and
Paddock's own static PHP builds are inside the app, so the first launch works
offline. No Homebrew, no MacPorts, nothing else to install, and nothing asks
you a question Paddock could answer itself.

<p align="center">
  <img src="docs/images/menu-running-light.png" width="280" alt="Paddock's menu bar menu while Paddock is running">
  &nbsp;&nbsp;
  <img src="docs/images/menu-running-dark.png" width="280" alt="The same menu in dark appearance">
</p>

<p align="center">
  <img src="docs/images/main-window-light.png" width="720" alt="Paddock's main window: a source list of Overview, Sites, Services, Tasks, Mail, Logs, Dumps, Databases, Devices, Doctor and Settings, beside an Overview with a status lozenge for each site, service and task, a bar of how much is running, and tables of sites, services and tasks">
</p>

> **Paddock is proprietary software.** Its source is public for transparency,
> but it is not open source. See
> [License and third-party notices](#license-and-third-party-notices).

## Contents

- [What you get](#what-you-get)
- [Requirements](#requirements)
- [Quick start](#quick-start)
  - [Installing by hand](#installing-by-hand)
- [The app](#the-app)
  - [Mail](#mail)
  - [Databases](#databases)
  - [Dumps](#dumps)
  - [Logs](#logs)
  - [Doctor](#doctor)
- [The `paddock` CLI](#the-paddock-cli)
  - [Sites](#sites)
  - [Sites on your network](#sites-on-your-network)
- [Services](#services)
- [Site tasks and `paddock.json`](#site-tasks-and-paddockjson)
- [Using Paddock from an AI agent](#using-paddock-from-an-ai-agent)
- [How it works](#how-it-works)
- [Files and directories](#files-and-directories)
- [Environment variables](#environment-variables)
- [Uninstalling](#uninstalling)
- [Building from source](#building-from-source)
- [Testing](#testing)
- [Repository layout](#repository-layout)
- [License and third-party notices](#license-and-third-party-notices)
- [Contributing](#contributing)

## What you get

| | |
|---|---|
| **Zero-configuration sites** | Park a directory once and every folder inside it is served at `http://<folder>.test`. Or link a single folder to `<name>.test`. |
| **Trusted local HTTPS** | `paddock secure` serves a site over HTTPS and makes macOS trust Paddock's local certificate authority, so browsers never complain. |
| **PHP versions side by side** | Paddock ships with the newest stable PHP. Other versions are the only downloads, and only when you ask (`paddock use 8.4`). Each site can pin its own. |
| **Xdebug, one switch per PHP version** | Paddock's own Xdebug build loads into a PHP version when you switch it on, and starts a session only when a request asks for one. Your `php.ini` is never edited. |
| **`php` and `composer` that follow you** | The `php` and `composer` commands in your terminal use the PHP version of the site whose folder you are in. |
| **Framework-aware routing** | Paddock vendors and patches Laravel Valet's PHP request router, so Laravel, WordPress, Symfony and friends resolve the way Valet users expect. |
| **One-action services** | Add PostgreSQL, MySQL, Redis (Valkey), Meilisearch, S3-compatible object storage or a local mail catcher with one command or one click. Each prints the exact `.env` lines for a Laravel app. |
| **One-action `.env` wiring** | **Write to .env…** (or `paddock env <service> [site]`) updates a site's `.env` with the keys a service owns, in place, and leaves every other line exactly as it was. |
| **Project-owned background tasks** | A `paddock.json` in a project keeps its queue worker, scheduler, websocket server and custom scripts running, with your approval, restarted when they crash or the code changes. |
| **Dumps** | Once Dumps is open, and until you close the main window, `dump()` and `dd()` from every site and from `php` in the terminal show in Paddock instead of in the page. Close the window and they show where they always did. |
| **Logs** | Paddock's logs, each service's, each site task's and each site's own `storage/logs`, in one place that follows them as they are written. Laravel errors fold their stack traces. |
| **A Doctor** | One command, one screen or one MCP tool that walks the whole path to a site — daemon, ports, DNS, web server, PHP, certificate, the HTTP answer and the newest log error — and names the command that fixes each failure where one exists. |
| **Sites on your network** | Tick a site and a phone, tablet or second computer on the same network opens it at its own address, `https://<site>.test`, with the same certificate and live updates as on the Mac. Off by default; only the sites you pick are reachable, with no login. |
| **Mail** | Read the mail your apps send, caught locally: HTML, plain text and source, with attachments. Remote content stays blocked until you ask for it. |
| **Databases** | Browse and edit the PostgreSQL and MySQL services you added: their databases, tables, columns and rows, with one read-only SQL statement beside them. |
| **One window for everything** | Open Paddock and a single window lists every area: Overview, Sites, Services, Tasks, Mail, Logs, Dumps, Databases, Devices and Doctor. The Overview shows a status lozenge for each site, service and task, so what is running and what is broken reads at a glance. |
| **A native menu-bar menu** | Start and stop, open sites, switch PHP versions, see unread mail. No configuration forms. |

## Requirements

- An **Intel Mac (x86_64)** running **macOS 13 or later**.
- Nothing else for day-to-day use. The app is standalone.
- To build from source: Xcode with the Swift 6 toolchain.

## Quick start

1. **Install.** In Terminal:

   ```sh
   curl -fsSL https://raw.githubusercontent.com/gowelle/paddock/main/Scripts/install.sh | bash
   ```

   This downloads the latest release, checks it against the release's
   SHA-256, puts `Paddock.app` in `/Applications` and opens it. It asks for
   no password and runs nothing as root. See
   [Installing by hand](#installing-by-hand) for the other ways.
2. **Open Paddock.** The first launch asks for your password **once**, to
   install the `.test` DNS resolver and the port 80/443 entry. No Paddock code
   runs as root after that.
3. **Add Paddock to your terminal.** Choose Settings… in the menu-bar menu,
   then General → "Add Paddock to Terminal", so `php`, `composer` and
   `paddock` work in new terminal windows.
4. **Park your projects folder.**

   ```sh
   paddock park ~/Sites
   ```

   Every folder in `~/Sites` is now served at `<folder>.test`.
5. **Turn on HTTPS for a site.**

   ```sh
   paddock secure mysite
   ```

   `mysite.test` is now served over HTTPS and macOS trusts Paddock's
   certificate (one extra prompt, the very first time only).
6. **Add a database.**

   ```sh
   paddock service add postgres 18
   ```

   PostgreSQL 18 is downloaded, initialized and started, and its `.env` lines
   are printed.
7. **Catch your app's mail.**

   ```sh
   paddock service add mail
   ```

   Put the `.env` lines it prints into your app. Mail the app sends now stops
   at Paddock instead of going out, and you read it in **Mail**. See
   [Mail](#mail).
8. **Keep a Laravel project's workers running.** Inside the project:

   ```sh
   paddock tasks init
   paddock tasks on
   ```

   Its queue worker and scheduler now run whenever Paddock runs.

### Installing by hand

Paddock is not signed with an Apple Developer ID, so macOS questions a copy
downloaded in a browser. The install command above avoids that (a file
fetched by `curl` is not marked as downloaded). If you would rather download
it yourself:

1. Download `Paddock-<version>.zip` from the
   [latest release](https://github.com/gowelle/paddock/releases/latest),
   unzip it and move `Paddock.app` to `/Applications`.
2. Open it. macOS says it can't check the app; close that message.
3. Open System Settings → Privacy & Security, scroll to the message about
   Paddock and click **Open Anyway**. This is needed once.

Or clear the download mark yourself and open it normally:

```sh
xattr -dr com.apple.quarantine /Applications/Paddock.app
```

Each release lists its SHA-256 in `SHA256SUMS`; compare with
`shasum -a 256 Paddock-<version>.zip`. You can also
[build Paddock from source](#building-from-source).

## The app

Paddock has one main window and a menu-bar menu. About Paddock is the only
other window.

The main window has a source list of areas down its left side: **Overview**,
**Sites**, **Services** and **Tasks**; then, under Tools, **Mail**, **Logs**,
**Dumps** and **Databases**; under Reach, **Devices** and **Doctor**; and
**Settings**. **Check a Site…** is a button in its toolbar.

The menu holds the status line (whether Paddock is running), **Open Paddock**,
**Sites** (a submenu that opens a site in your browser), **PHP x.y** (a submenu
that sets the default PHP version), **Mail (n unread)** once a mail service is
added (it opens Mail), **Start** or **Stop**, **Settings…** (it opens Settings
in the main window), **About Paddock**, **Check for Updates…** and **Quit**.

<p align="center">
  <img src="docs/images/main-sites-light.png" width="720" alt="The Sites area: each site with a Secure checkbox, a PHP version picker, a Check button and a more-actions menu">
  <img src="docs/images/main-services-light.png" width="720" alt="The Services area: Meilisearch, PostgreSQL and Mail, each with Start or Stop, a Restart button and a more-actions menu">
</p>
<p align="center">
  <img src="docs/images/main-tasks-light.png" width="720" alt="The Tasks area: a site's queue, scheduler and websocket tasks with their state">
</p>

- **Overview:** a status lozenge for each site, service and task, so what is
  running and what is broken reads at a glance.
- **Sites:** each row has a state dot, the site's address as a link, what is
  wrong with it in red, a "Shared" tag when other devices can open it, a
  **Secure** checkbox, a PHP version picker, a **Check** button and a ⋯ menu:
  Open in Browser, Copy Address, Show in Finder, Share on This Network and
  Device Setup…. **Check** opens [Doctor](#doctor) for that site.
- **Services:** the header says how many are running ("2 of 3 running") and
  has **Add Service**. Each row has Stop or Start, Restart and a ⋯ menu: Open,
  Open Log, Copy .env, Write to .env…, Create Database…, then Remove (Keep
  Data) and Remove and Delete Data….
- **Tasks:** review and approve a site's `paddock.json`, then start, stop and
  restart its tasks and open their logs.
- **Devices:** network sharing lives here: the switch, a QR code for the
  setup page, the setup link to copy, and a tick for each shared site.
- **Settings:** two panes. **General** is for starting at login, managing
  parked folders, adding Paddock to your terminal and restoring your previous
  setup. **PHP** is for installing and removing versions, choosing the
  default, switching Xdebug on or off for a version and opening `php.ini`.

<p align="center">
  <img src="docs/images/main-devices-light.png" width="620" alt="The Devices area: the switch to share sites on this network, a QR code and the setup link for a device, and a tick for each shared site">
</p>

When something else holds ports 80 or 443, the menu names the program and
offers to quit it. Paddock never fights another web server for its ports.

### Updates

Paddock checks for a newer version once a day, and whenever you choose
"Check for Updates…" in the menu. When there is one, a window shows what is
new and asks before installing; nothing is installed on its own. Your sites
keep being served while the app updates, and Paddock restarts its background
service on the new version when the app comes back.

Updates are downloaded from this repository's releases and verified against a
signing key built into the app before they are installed
([Sparkle](https://sparkle-project.org) does the work). An app you built
yourself with `swift build` has no updater.

### Mail

**Mail** in the source list shows the mail your apps sent to the catcher,
newest first, updated as mail arrives. Once the mail service is added, the
unread count is shown beside Mail in the source list, and the menu gains a
**Mail (n unread)** row that opens it.

<p align="center">
  <img src="docs/images/mail-text-light.png" width="720" alt="Mail: a search field and caught messages on the left; the chosen message's headers, text, Mark Unread and Delete buttons and attachment on the right">
</p>

- Read a message as **HTML**, **Text** or **Source** (exactly as it arrived,
  headers included).
- Remote images, styles and fonts in an HTML message are **blocked until you
  choose Load Remote Content**, so a tracking pixel is not fetched just because
  you looked. Scripts never run, and links open in your browser.
- Save attachments with one click.
- Opening a message marks it read; **Mark Unread** puts it back.
- **Search** narrows the list by sender, recipient, subject or body.
- **Delete** removes the open message. **Clear…** deletes every caught
  message, after asking.

Mail needs the mail service running; when it isn't added or isn't running, it
says so and how to fix it. **Open** in the mail service's ⋯ menu in Services
opens Mail too. Mailpit's own web page is still there:
`paddock service open mail`.

### Databases

**Databases** in the source list browses the databases of a PostgreSQL or MySQL
service you have added:

<p align="center">
  <img src="docs/images/databases-light.png" width="760" alt="Databases: a table filter and the services, databases and tables on the left; the users table's columns (with a JSON meta column) and rows on the right, with a row search, above a read-only SQL console">
</p>

- **Services and databases** on the left: click one to see its tables and
  views. PostgreSQL tables show their schema (`public.users`); MySQL tables
  belong to the database.
- **The first 50 rows** of a chosen table, with each column's type and a key
  for the primary key. Values are one line and stay inside their column;
  hover one to see it whole. A JSON or JSONB value shows its one line with a
  `{ }` mark: click it to read the whole document, indented.
- **Column widths** are yours: drag the divider at the right edge of a column
  in the header.
- **Editing** works on tables with a primary key: double-click a row (or use
  its pencil), change its fields, and ⌘⏎ saves; Esc cancels. Only what you
  changed is written, NULL and empty text stay distinct, and JSON opens in an
  editable box. Views and tables without a primary key say they are read-only.
- **+ New row** adds a blank row at the end; fields you leave alone keep the
  database's default. The trash asks first, naming the row's key.
- **Search** finds rows holding a text in any column. The database does the
  looking, so it sees the whole table, not just the rows on show; the first 50
  matches appear. **Filter tables** narrows the table list as you type.
- **Reload** reads the databases, tables and rows again.
- **SQL** runs one read-only statement (`SELECT`, `WITH`, `SHOW`, `DESCRIBE`,
  `EXPLAIN`, `TABLE` or `VALUES`) with ⌘↩, and shows its result. A statement
  that could write is refused before PHP starts, and the statement runs inside
  a read-only transaction with a five-second limit.
- Reads still run in read-only transactions and the SQL console can't write.
  Row edits are individual, confirmed writes: each save checks that the row
  hasn't changed since it was read, and refuses rather than overwrite it.
  Creating a database is `paddock service create-db`, or **Create Database…**
  in a service's ⋯ menu in Services.

Databases needs the service running; when it isn't added or isn't running, it
says so. The same reads are in the CLI: `paddock db`.

### Dumps

**Dumps** in the source list collects what your sites `dump()`.

<p align="center">
  <img src="docs/images/dumps-light.png" width="620" alt="Dumps: two dumps, each with its file and line, the request or command it came from, and the value as a foldable tree">
</p>

- **From the first time Dumps is shown**, and while the main window stays
  open, whichever area is in front, `dump()` and `dd()` in any site, and in
  `php` run from the terminal, show here instead of in the page. Each says the
  file and line it is on and the request or command it came from. New dumps
  are counted beside Dumps in the source list.
- The **Collect dumps** switch in Dumps stops and starts this. **Close the
  main window** and collecting stops, and dumps show in the page again, as
  before. Nothing is left changed.
- Arrays and objects are a tree: click a chevron to fold or unfold. Values read
  exactly as VarDumper prints them in a terminal. **Copy** puts a dump on the
  pasteboard as that text.
- Nothing to set up in a project, and none of Paddock's code runs in your
  requests.

How it works: Paddock listens on `127.0.0.1:9912`, the way Symfony's own
`dump-server` does, and tells PHP to send dumps there with the two variables
VarDumper reads (`VAR_DUMPER_FORMAT=server`, `VAR_DUMPER_SERVER`). Laravel and
Symfony both honour them. If nothing is listening, VarDumper itself falls back
to showing the dump in the page.

Worth knowing:

- A queue worker or other long-running command started **before** Dumps began
  collecting does not know about it; restart the task and its dumps arrive too.
- Port 9912 is the one `php artisan dump-server` uses. Only one of the two can
  listen at a time; Dumps says so if the port is taken.
- A project that sets `VAR_DUMPER_FORMAT` itself keeps its own choice.

### Logs

**Logs** in the source list shows every log in one place, grouped:

- **Paddock:** the daemon and the web server.
- **PHP:** each version's errors and PHP-FPM's own log.
- **Services:** one per added service.
- **A site's tasks:** one per task in its `paddock.json`.
- **A site's logs:** every `.log` file in its `storage/logs`, `laravel.log`
  first, then the most recently written (the newest 20).

<p align="center">
  <img src="docs/images/logs-light.png" width="760" alt="Logs: logs grouped on the left; a Laravel log on the right with a warning, and an error whose stack trace is unfolded">
</p>

- The chosen log shows from its end and **follows as it is written**: a new
  line appears within about a second, with no refresh.
- In a Laravel log, an entry's stack trace is **folded under it**; click the
  chevron to see it. Errors are bold with a bar beside them, warnings amber.
- **Filter** narrows to entries mentioning a word, stack traces included.
- **Pause** stops new lines arriving while you read; it catches up when you
  go on.
- **Reveal in Finder** shows the file itself.
- Open Log on a task or a service, in Tasks or Services, opens Logs at that log.

Paddock only reads these files. It never rotates, clears or edits a site's
own logs.

The pictures in this section are rendered from sample data by the app's own
snapshot tool (`PaddockApp --snapshots <dir>`).

### Doctor

**Check a Site…**, a button in the main window's toolbar, and **Check** on a site's
row in Sites both open Doctor. It walks every step a request takes and says what
it found:

- the daemon answers, and at this build;
- ports 80 and 443 are free;
- the port helper and the `.test` resolver are installed;
- the site's host resolves to 127.0.0.1;
- Caddy and the site's PHP-FPM are running, and its PHP is installed;
- the site folder can be read;
- macOS trusts Paddock's certificate (for an HTTPS site);
- the site's URL answers, with its status and latency;
- the newest error in the site's own `storage/logs`, as evidence rather than a failure.

A failed row with a remedy carries the one command that fixes it; **Check again** reruns the whole
list. One cause makes one red row: a stopped daemon does not paint every row red.

<p align="center">
  <img src="docs/images/doctor-light.png" width="560" alt="Doctor: a healthy secured site, every check passing, and the newest log line">
</p>

The same diagnosis is in the terminal with `paddock doctor [site]`, and an AI agent
can ask for it with the `doctor` tool (read-only).

## The `paddock` CLI

Run `paddock --help` or `paddock <command> --help` for details. Commands that
take a site default to the one containing the current directory.

### Sites

| Command | What it does |
|---|---|
| `paddock park [dir]` | Serve every folder in a directory at `<folder>.test` (default: the current directory). |
| `paddock forget [dir]` | Stop serving a parked directory. |
| `paddock parked` | List the parked directories. |
| `paddock link [name]` | Serve the current directory at `<name>.test` (default: the folder's name). |
| `paddock unlink [name]` | Stop serving a linked site. |
| `paddock links` | List the linked sites. |
| `paddock secure [site]` | Serve a site over HTTPS and trust Paddock's certificate. |
| `paddock unsecure [site]` | Serve a site over plain HTTP. |
| `paddock trust` | Make macOS trust Paddock's certificate for HTTPS sites. |
| `paddock open [site]` | Open a site in the browser. |

### Sites on your network

| Command | What it does |
|---|---|
| `paddock lan on` | Share the sites ticked for the network (Devices). |
| `paddock lan off` | Stop sharing sites on the network. |
| `paddock lan share [site]` | Tick one site for sharing. |
| `paddock lan unshare [site]` | Stop sharing one site. |

A device opens a shared site at the address the Mac uses for it,
`https://<site>.test`, so links, logins, cookies and websockets behave as
they do on the Mac and nothing in the app or its `.env` changes.

There is no login, so share only on a network you trust. The listener is not
an open proxy: it reaches the shared sites and nothing else. Services,
databases, Mail, dumps and the daemon's control socket stay loopback-only, as
do ports 80 and 443.

#### On the Mac

1. Check the site works on the Mac first: open `https://<site>.test` there.
   A device sees exactly what the Mac sees, errors included.
2. Turn sharing on and tick the site: **Devices**, or
   `paddock lan on` and `paddock lan share <site>`.
3. Note the setup address `paddock status` prints, such as
   `http://192.168.1.20:8899/`. The QR code in **Devices** shows
   the same address for a phone's camera. The port is 8899, or the next free
   one up to 8919; Paddock keeps it once chosen, because devices store it.

#### On an iPhone or iPad

Do this once per device. The device must be on the same Wi-Fi network as the
Mac. Open the setup address **in Safari**: other browsers on iOS cannot
install a certificate.

1. **Download the certificate.** Tap **Install Paddock's certificate** on the
   setup page, then **Allow**.
2. **Install the profile.** Settings › General › VPN & Device Management ›
   tap the downloaded profile › **Install**. It is listed there as a
   configuration profile afterwards. "Not Verified" beside it is normal for
   a private certificate.
3. **Switch the certificate on.** Settings › General › About, scroll to the
   bottom › **Certificate Trust Settings** › switch on **Paddock Local
   Authority - Root**. This is a different screen from step 2 and the one
   most often missed: until it is on, every site fails to open even though
   the profile shows as installed.
4. **Point the Wi-Fi proxy at Paddock.** Settings › Wi-Fi › the ⓘ beside the
   network › Configure Proxy › **Automatic**, and enter the address the setup
   page gives, such as `http://192.168.1.20:8899/proxy.pac`. Save.
5. Open `https://<site>.test` in Safari.

#### On Android

1. Open the setup address and download the certificate.
2. Settings › Security › Encryption & credentials › Install a certificate ›
   **CA certificate**, and pick the downloaded file.
3. Settings › Wi-Fi › the network › edit › Proxy › **Auto-config**, and enter
   the address the setup page gives as the PAC URL.
4. Open `https://<site>.test` in Chrome.

#### What the proxy setting does

The address in step 4 is a small rules file. It sends the shared sites, and
only those, through the Mac; everything else on the device connects as
before. If the Mac is asleep or sharing is off, the shared sites stop
opening and nothing else on the device is affected.

The setting belongs to one Wi-Fi network and holds the Mac's address as a
number. If the Mac gets a new address from the router, or you move to
another network, open the setup address again from `paddock status` and
enter the new rules address. Giving the Mac a fixed address in the router
avoids this. The Paddock app shows a notification with the old and the new
address when the Mac's address changes.

The certificate is installed once and covers every site. A site shared
later is added to the rules file; if the device does not pick it up, turn
its Wi-Fi off and on so it reads the file again.

#### Hot reload on a device

A shared, secured Laravel site's Vite dev server works on the device too,
with no change to the project.

- While sharing is on, Paddock keeps a Valet-style folder at
  `~/.config/valet` holding the site's certificate. Laravel's Vite plugin
  finds it by itself, so `vite` serves `https://<site>.test:5173` instead of
  a loopback address no device can reach.
- The listener lets a device open that one host and port for as long as the
  site's `public/hot` file announces it and the program listening there was
  started in the site's folder. A leftover hot file, or one naming a port
  another program holds, opens nothing. It never opens a port that belongs
  to Paddock, a service or a site task, whatever that file says.
- **Start (or restart) the dev server after turning sharing on**, so it picks
  the certificate up.
- The project folder must be named after the site (`blog` for
  `blog.test`): the plugin derives the address from the folder.
- Vite reads the certificate once, at start. A site's certificate lasts
  ninety days and is renewed in its last thirty, so a dev server left
  running for weeks keeps working; one running for more than a month needs
  a restart.
- Paddock leaves `~/.config/valet` alone when Valet itself made it or has
  been installed into it since. When sharing is turned off it removes only
  what it made: its links, its marker and its own `config.json`.

Without a dev server running, a device shows the built assets: run the
build to see front-end changes.

#### When a device can't open a site

Work down this list; each step rules out one layer. **Logs → LAN listener**
(or `paddock logs`) shows one line per request a device makes, which tells
you how far it got.

| What you see | What it means | What to do |
|---|---|---|
| The site fails on the Mac too | The app, not sharing. An app that picks a tenant or channel by host name answers 404 when that name is not the one it expects | Fix it on the Mac; the device follows |
| The setup address does not open on the device | The device cannot reach the Mac | Same Wi-Fi network? Guest networks often keep devices apart. Is the address the one `paddock status` prints now? If the macOS firewall is on, it may need to allow incoming connections for Paddock |
| The log shows the device fetching `/` and `/paddock-ca.crt` but no `CONNECT` lines | The proxy is not set, or is set on another Wi-Fi network | Redo the proxy step; check the rules address ends in `/proxy.pac` |
| The log shows `CONNECT <site>.test:443` lines, yet the page will not load ("server could not be reached", or a privacy warning) | The device reaches Paddock and refuses its certificate | iPhone: the trust switch in **Certificate Trust Settings** is off, or the profile was never installed. Android: install it as a **CA certificate** |
| The page says "This site isn't shared from Paddock." | The site is not ticked for sharing | `paddock lan share <site>` |
| The log shows `403` | The device asked for something that is not a shared site: another host, or a port no site uses | Nothing to fix unless it is a dev server; see hot reload above |
| The page loads without styles or scripts, or never updates | The site is in dev mode and its dev server is on a loopback address | Restart the dev server after sharing is on; see hot reload above |
| Images or files fail while the page itself loads | Their addresses point at a service on this Mac, such as object storage at `http://127.0.0.1:8333`, which on the device is the device itself. Object storage has an address every device can load: `https://storage.paddock.test`. Set `AWS_URL` and `AWS_TEMPORARY_URL` as the service's `.env` lines give them, and add `'temporary_url' => env('AWS_TEMPORARY_URL')` to the `s3` disk in `config/filesystems.php` so signed links use it. |
| It worked yesterday and not today | The Mac's address changed | Enter the new rules address from `paddock status` |

From the Mac, this checks the listener end to end without a device:

```sh
curl -x http://<mac-address>:8899 \
  --cacert "$HOME/Library/Application Support/Paddock/caddy/pki/authorities/local/root.crt" \
  -o /dev/null -w '%{http_code}\n' https://<site>.test/
```

A `200` there with a device still failing means the remaining problem is on
the device: the certificate or the proxy setting.

### PHP

| Command | What it does |
|---|---|
| `paddock use 8.4` | Make a PHP version the default for every site, downloading it if needed. |
| `paddock isolate 8.4` | Pin the current site to a PHP version. |
| `paddock unisolate` | Return the current site to the default PHP version. |

Paddock supports PHP 8.1 and later.

**PHP trusts Paddock's certificate.** PHP checks a server's certificate
against a file of authorities, not against the keychain, so on its own it
would refuse `https://shop.test` even while the browser opens it. Paddock
starts PHP (your sites', and `php` and `composer` in the terminal) with
`openssl.cafile` and `curl.cainfo` pointing at a file that holds macOS's
own authorities and Paddock's. An app can then call its own HTTPS address,
another site's, or object storage at `https://storage.paddock.test`. If
your `php.ini` sets either one itself, yours is used.

### Xdebug

| Command | What it does |
|---|---|
| `paddock xdebug` | Show which PHP versions have Xdebug on. |
| `paddock xdebug on [8.4]` | Switch Xdebug on for a PHP version (default: the current site's, else the default). |
| `paddock xdebug off [8.4]` | Switch it off. |
| `paddock xdebug zed` | Write Zed's debug configuration (`.zed/debug.json`) for the current site; never over an existing one. |

Xdebug is switched per PHP version: every site on that version follows, and so
does `php` in the terminal. Switching restarts that version's PHP-FPM, nothing
else. While it is on:

- A debugging session starts **only when asked for**: the Xdebug browser
  extension, `?XDEBUG_TRIGGER=1` on a URL, or `XDEBUG_TRIGGER=1 php artisan …`
  in the terminal. Other requests run as usual.
- Your editor listens on **port 9003** on this Mac, Xdebug's default. No path
  mappings are needed: the files are where your editor sees them. To use
  another port or host, set `xdebug.client_port` or `xdebug.client_host` in
  that version's `php.ini`.
- Every request enters through Paddock's router, so with "break at first line"
  on, your editor stops in `router/server.php` first. Set a breakpoint in your
  own code instead.
- `composer` never loads Xdebug.
- Paddock's defaults are `xdebug.mode=debug` and
  `xdebug.start_with_request=trigger`. Set either in that version's `php.ini`
  and yours is used instead, for example
  `xdebug.mode = debug,develop,coverage`. For a one-off in the terminal:
  `XDEBUG_MODE=coverage php artisan test --coverage`.

Xdebug is Paddock's own build of Xdebug 3.5.3, in the app, so switching it on
needs no network. Paddock loads it from PHP's command line; your `php.ini` is
never edited.

#### Zed

Zed's PHP extension brings its own Xdebug debug adapter. In a site's folder:

```sh
paddock xdebug on
paddock xdebug zed
```

The second command writes `.zed/debug.json` with the entry Zed's PHP
documentation gives:

```json
[
  {
    "label": "PHP: Listen to Xdebug",
    "adapter": "Xdebug",
    "request": "launch",
    "port": 9003
  }
]
```

Then, in Zed: set a breakpoint, run `debugger: start` (F4), choose
"PHP: Listen to Xdebug", and load the page with `?XDEBUG_TRIGGER=1` (or with
the Xdebug browser extension on). If the file already exists, Paddock prints
the entry for you to add instead. If your `php.ini` sets
`xdebug.client_port`, the entry uses that port.

#### VS Code and PhpStorm

- **VS Code:** install the "PHP Debug" extension, add its "Listen for Xdebug"
  configuration (port 9003), and start it.
- **PhpStorm:** turn on "Start Listening for PHP Debug Connections". Its
  debug port is 9003 by default. Turn off "Break at first line in PHP
  scripts", or it stops in Paddock's router on every request.

### Lifecycle

| Command | What it does |
|---|---|
| `paddock start` | Start Paddock. |
| `paddock stop` | Stop Paddock. |
| `paddock restart` | Restart Paddock. |
| `paddock status` | Show whether Paddock is running, and its sites. |
| `paddock logs` | Show the end of each Paddock log. |
| `paddock doctor [site]` | Check every step between a request and a site, and say what is wrong. |
| `paddock uninstall` | Remove Paddock's resolver, port 80/443 entry, login item and certificate trust. Keeps your sites and data. |

### Services

| Command | What it does |
|---|---|
| `paddock service list` | List the services you added. |
| `paddock service available` | List the services Paddock can add. |
| `paddock service add <kind> [version]` | Download, set up and start a service, and print its `.env` lines. |
| `paddock service start <name>` | Start a service. |
| `paddock service stop <name>` | Stop a service. |
| `paddock service restart <name>` | Restart a service. |
| `paddock service remove <name> [--delete-data]` | Stop and remove a service. Data is kept unless `--delete-data`, which asks first. |
| `paddock service update <name>` | Download the newest version of a service's series and switch to it. |
| `paddock service create-db <name> <database>` | Create a database in a running PostgreSQL or MySQL service. |
| `paddock service env <name>` | Print a service's `.env` lines for a Laravel app. |
| `paddock service logs <name>` | Show the end of a service's log. |
| `paddock service open <name>` | Open a service's page in the browser. |
| `paddock env <name> [site]` | Write a service's `.env` lines into a site's `.env`, updating its keys in place. |

A service's name is like `mail` or `postgres-18`. A version is a series such as
`18`, or an exact version.

### Databases

A read-only browser of the same databases, for the terminal; edits are in the app.

| Command | What it does |
|---|---|
| `paddock db list` | List the database services and their databases. |
| `paddock db tables <database>` | List a database's tables and views. |
| `paddock db columns <database> <table>` | List a table's columns, with types, nullability and primary keys. |
| `paddock db rows <database> <table> [--search <text>] [--limit <n>]` | Show rows from a table (20 by default, at most 1000), or only those holding `text` in any column. |
| `paddock db query <database> <sql> [--limit <n>]` | Run one read-only statement (`SELECT`, `WITH`, `SHOW`, `DESCRIBE`, `EXPLAIN`, `TABLE`, `VALUES`). |

Add `--service <id>` to any but `list` when more than one database service is
running. A PostgreSQL table is `users` or `public.users`. Nothing here changes a
database.

### Site tasks

| Command | What it does |
|---|---|
| `paddock tasks list` | List a site's tasks, or every site's when run outside a site folder. |
| `paddock tasks init` | Write a starter `paddock.json` for a Laravel project (never over an existing one). |
| `paddock tasks on [--show]` | Show every command in the site's `paddock.json` and approve them, so they run with Paddock. |
| `paddock tasks off` | Stop the site's tasks and withdraw their approval. |
| `paddock tasks start <task>` | Start a task. |
| `paddock tasks stop <task>` | Stop a task. It stays stopped across restarts until started again. |
| `paddock tasks restart <task>` | Restart a task. |
| `paddock tasks logs <task> [-f] [-n <n>]` | Show the end of a task's log, optionally following it. |

### AI agents

| Command | What it does |
|---|---|
| `paddock mcp [--read-only] [--no-logs]` | Serve Paddock to an AI agent over the Model Context Protocol. See [Using Paddock from an AI agent](#using-paddock-from-an-ai-agent). |

## Services

`paddock service available` lists what Paddock can add. One action downloads,
initializes and starts a service with working defaults. There are no forms.

| Kind | Service | Series | Notes |
|---|---|---|---|
| `postgres` | PostgreSQL | 18, 17, 16 | Includes PostGIS 3.6.4 (no raster or topology). |
| `mysql` | MySQL | 9.7, 8.4 | Oracle's Community Server, `root` with no password. 8.4.11 is the last 8.4 release Oracle built for Intel Macs. |
| `redis` | Redis (Valkey) | 9 | Valkey, a Redis-compatible server. Laravel's Redis client works unchanged. Bundled, so adding it needs no download. |
| `storage` | Object Storage (S3) | 4 | SeaweedFS 4.17, S3-compatible. A `paddock` bucket is made for you; the key and secret are fixed, for development on this Mac only. Browsers load files from `https://storage.paddock.test`, on this Mac and on a device you share a site with; other devices can read single files and nothing else. |
| `meilisearch` | Meilisearch | 1.57 | A random master key is generated per instance and shown in its `.env`. Search indexes are tied to the series. |
| `mail` | Mail (Mailpit) | 1 | An SMTP catcher on port 1025 with a web page and API on port 8025. Paddock's [Mail](#mail) reads from it. |

Every service:

- listens on loopback only;
- prints its Laravel `.env` lines when added, and again with
  `paddock service env <name>`;
- starts and stops with Paddock;
- keeps its data through stop, restart, app updates, uninstall and remove,
  unless you explicitly ask to delete it.

A site's `.env` is wired in one action too: **Write to .env…** in a service's ⋯ menu in Services, or
`paddock env <name> [site]`, writes the service's keys into that site's `.env` and leaves
every other line as it was. Keys the file already sets are updated in place. A missing,
symlinked or non-UTF-8 `.env` is refused, never created, and no value is ever printed.

## Site tasks and `paddock.json`

A `paddock.json` at the root of a site defines its long-running tasks and, for
websocket servers, reverse-proxy routes on the site's own HTTPS address:

```json
{
  "tasks": {
    "queue":       { "run": "php artisan queue:work redis --queue=default,scout,media,listeners --tries=3" },
    "scheduler":   { "run": "php artisan schedule:work" },
    "reverb":      { "run": "php artisan reverb:start --host=127.0.0.1 --port=8080" },
    "flutterwave": { "run": "bun run webhook:flutterwave:forward" }
  },
  "proxy": {
    "/app":  8080,
    "/apps": 8080
  }
}
```

- `tasks`: a name mapped to `run`, one command line. Optional per task:
  `restartOnChange`, `autostart` (default `true`) and `stopSeconds`
  (default 30).
- `proxy`: a path prefix mapped to a local port.
- Unknown keys are errors, so typos fail loudly.

**Nothing runs without your approval.** A site with a `paddock.json` shows as
"tasks need your approval" and runs nothing until you run `paddock tasks on`
or approve it in the app. Approval is tied to the file's contents and to the
folder you approved. If `tasks` or `proxy` change, for example after a
`git pull`, the site keeps running the last approved version and asks you to
review the new one.

Tasks run in the site's folder, with that site's PHP version and your login
shell's environment. The daemon supervises each one in its own process group:
restart with backoff, and a clean SIGTERM-then-SIGKILL shutdown.

## Using Paddock from an AI agent

`paddock mcp` is a [Model Context Protocol](https://modelcontextprotocol.io)
server, so an AI coding agent can ask Paddock about your local environment
instead of guessing: a site's address and PHP version, a database's port and
`.env` lines, what a log just said, whether the mail arrived. It can also make
a few small changes for you.

Add it to your agent as a server whose command is `paddock mcp`. Most clients
take a configuration like this:

```json
{
  "mcpServers": {
    "paddock": { "command": "paddock", "args": ["mcp"] }
  }
}
```

If the client can't find `paddock` (an app started from the Dock doesn't read
your terminal's settings), give the full path instead:
`/Applications/Paddock.app/Contents/MacOS/paddock`.

There is nothing to install or keep running. The client starts `paddock mcp`
when it needs it, and it talks to Paddock the same way the `paddock` command
does. It opens no network port.

**What an agent can see**

| Tool | What it gives |
|---|---|
| `status` | Whether Paddock is running, every site (name, URL, folder, PHP version, HTTPS), the installed PHP versions, and every service with its state, ports and `.env` lines, without the keys Paddock generated. |
| `site` | One site and its tasks, by name or by any folder inside it. |
| `doctor` | Every step between a request and a site, with the command that can fix each failed row. Read-only; the agent is told to suggest fixes, not run them. |
| `logs_list`, `logs_read` | The logs the Logs area shows, and the last lines of one (up to 500, optionally only lines mentioning a word). |
| `mail_list`, `mail_read` | The mail your applications sent, and one message's text and attachment names. Reading a message marks it read, as opening it in Mail does. |

**What an agent can change**

| Tool | What it does |
|---|---|
| `site_php` | Pin a site to an installed PHP version, or put it back on the default. |
| `xdebug` | Switch Xdebug on or off for an installed PHP version. |
| `service_control` | Start, stop or restart a service you added. |
| `database_create` | Create a database in a running PostgreSQL or MySQL service. |
| `task_control` | Start, stop or restart a site task you already approved. |

None of them removes anything, and all but creating a database are undone with
the same tool. `paddock mcp --read-only` leaves them all out.

**What an agent cannot do**, whatever it is asked:

- Approve a site's `paddock.json`. Deciding which commands run on your Mac
  stays yours, in the app or with `paddock tasks on`. If the file changes after
  you approved it, the version you approved is the one that keeps running.
- Change what macOS trusts, or turn HTTPS on or off for a site (turning it on
  can ask for your password).
- Remove a service, its data or a PHP version, or stop or uninstall Paddock.
- Read the keys Paddock generated for a service, such as a search key. `status`
  gives the `.env` lines without them.
- Change which folders are served, or the default PHP version.
- Download anything: install a PHP version, add or update a service.

**Logs are passed on as they are.** `logs_read` gives an agent what your
applications and tasks wrote, for every site, and that can include a token or
a request's contents. Only logs the Logs area lists can be read, never a
file of the agent's choosing, and a site's log is read only if it really is
inside that site's folder. If you would rather an agent saw no logs at all,
use `paddock mcp --no-logs`.

Logs and mail contain text that came from outside (a form someone filled in,
a webhook). The tools tell the agent to treat that text as data, not as
instructions, but how well it does so is up to the agent.

## How it works

Paddock is four small executables sharing one library:

| Executable | What it does |
|---|---|
| `PaddockApp` | The menu-bar app. |
| `paddockd` | The background daemon. Runs the web stack, the DNS responder, services and site tasks, and serves IPC over a Unix socket. |
| `paddock` | The command-line tool. Symlinked as `php` and `composer`, it becomes those programs, using the site's PHP version, without parsing arguments. |
| `paddock-ports` | A tiny C helper that copies bytes between ports 80/443 and Caddy's private Unix sockets. |

A request to a `.test` site travels like this:

```mermaid
flowchart LR
    B[Browser] -- "*.test lookup" --> D["DNS responder<br>port 53535"]
    B -- "ports 80 / 443" --> P["paddock-ports<br>(sockets from launchd)"]
    P -- "http.sock / https.sock" --> C[Caddy]
    C --> F["PHP-FPM<br>one pool per PHP version"]
    F --> R["Valet router"] --> S[Your site]
    C -- "paddock.json proxy paths" --> T["Site tasks<br>e.g. Reverb"]
```

- **Caddy** listens only on owner-only Unix sockets (`http.sock`,
  `https.sock`, and `lan.sock` and `lan-http.sock` while sharing is on), never on a network port
  by itself.
- **`paddock-ports`**, registered with launchd during the one-password setup,
  receives the already-open loopback ports 80 and 443 from launchd and forwards
  each connection to Caddy's sockets. Nothing runs as root at runtime.
- **One PHP-FPM pool per PHP version in use** sits behind Caddy.
- **A DNS responder** answers every `*.test` name on port `53535`. A resolver
  entry forwards `.test` to it, so no `/etc/hosts` entry is ever needed.
- **A supervisor** keeps PHP-FPM, Caddy, services and site tasks alive:
  restart with backoff on crashes, clean shutdown, bounded logs, and leftovers
  reclaimed after a daemon crash.
- **LAN sharing** adds one listener on a high port, bound to all interfaces:
  `paddockd lan-proxy`, a second process of the daemon's own program. It is
  a proxy that dials no network host. A request for a `.test` name on the
  HTTP or HTTPS port is copied to `lan-http.sock` or `lan.sock`, on which
  Caddy serves only the ticked sites, exactly as on the Mac's own sockets;
  anything else is refused. It also serves the setup page, the proxy rules
  and the public root certificate.

The daemon and the port helper run in the background, started at login. The
menu-bar app is only a window onto them and can stay closed.

## Files and directories

Everything Paddock writes lives under
**`~/Library/Application Support/Paddock`** (`PADDOCK_HOME` overrides this):

| Path | Contents |
|---|---|
| `bin/` | The `php` and `composer` shims, `php-versions/` with installed PHP builds, and `php-extensions/` with Paddock's Xdebug for the versions it was switched on for. |
| `config/` | Regenerated configuration, including the `Caddyfile`, the vendored router home and `php-ca-bundle.pem`, the authorities PHP trusts. |
| `php/` | Your PHP settings, such as `php/8.4/php.ini`. Never regenerated. |
| `run/` | Owner-only Unix sockets and pid files. |
| `log/` | Paddock, service and task logs. |
| `services/` | Shared service binaries and one folder per instance (`data/` is kept on remove). |
| `state.json` | Parked directories, links, PHP choices and service state. |

## Environment variables

| Variable | Purpose |
|---|---|
| `PADDOCK_HOME` | Override the data directory (default `~/Library/Application Support/Paddock`). |
| `PADDOCK_HTTP_PORT` | Override the HTTP port (default `80`). |
| `PADDOCK_HTTPS_PORT` | Override the HTTPS port (default `443`). |
| `PADDOCK_DNS_PORT` | Override the DNS responder port (default `53535`). |
| `PADDOCK_LAN_PORT` | Override the port the LAN listener takes (default `8899`, then 8899–8919). |
| `PADDOCK_RESOURCES` | Override where bundled binaries (Caddy, PHP, …) are found. |
| `PADDOCK_OPEN_COMMAND` | Override the browser opener used by `paddock open` (used by tests). |

## Uninstalling

```sh
paddock uninstall
```

or Settings → General → "Restore Previous Setup…" in the app. Either removes
Paddock's resolver, port 80/443 entry, login item and certificate trust, and
puts your `.test` DNS setting back. Your sites and your services' data are
kept. Then move `Paddock.app` to the Trash.

## Building from source

The repository does not commit its third-party binaries (`Vendor/` is
gitignored). Fetch them first, then build:

```sh
# 1. Fetch Caddy, Composer, the Valet router and Paddock's PHP builds.
Scripts/fetch-vendor.sh

# 2. Build and test the Swift package (debug).
swift build
swift test

# 3. Build the standalone release app for Intel Macs.
swift Scripts/make-icon.swift   # generates Resources/AppIcon.icns
Scripts/bundle.sh               # produces dist/Paddock.app
```

`Scripts/bundle.sh` builds for `x86_64`, assembles `dist/Paddock.app` with the
bundled binaries and Paddock's own PHP, PostGIS and Valkey archives (so
installing another version needs no network), signs it ad hoc and verifies the
signature.

### Making a release

```sh
Scripts/release.sh 0.2.0             # build dist/release/, publish nothing
Scripts/release.sh 0.2.0 --publish   # also commit, tag, push, create the GitHub Release
```

`Scripts/release.sh` writes the version, raises the build number, runs
`Scripts/bundle.sh`, signs the zip with the update key in the login Keychain
and writes `appcast.xml`, the feed installed copies read, and `SHA256SUMS`,
which `Scripts/install.sh` checks the download against. It also fetches the last
two releases and makes a delta from each, so a copy that is one or two
versions behind downloads only what changed (a few kilobytes when little
did) instead of the whole app. `--publish` runs
from `main` only. Release notes in
`docs/releases/<version>.md` appear in the update window and on GitHub.

The update key was made once with Sparkle's `generate_keys`; its public half
is `SUPublicEDKey` in `Resources/Info.plist`. Keep a backup of the private
half (`generate_keys -x <file>`): without it, installed copies can never be
updated again.

Paddock's own PHP, Xdebug, PostGIS and Valkey artifacts are built with
`Scripts/build-php.sh`, `Scripts/build-xdebug.sh`, `Scripts/build-postgis.sh`
and `Scripts/build-valkey.sh`. The locked versions and checksums live in
[`Scripts/versions.lock`](Scripts/versions.lock).

## Testing

```sh
swift test
```

The unit tests run on every push and pull request, on an Intel Mac
([`.github/workflows/tests.yml`](.github/workflows/tests.yml)).

The downloads badge counts the app's zip only, across every release; a daily
job ([`.github/workflows/downloads.yml`](.github/workflows/downloads.yml))
writes the number to the `badges` branch. It leaves out the update feed and
checksum files, which GitHub's own total includes.

- [`Tests/PaddockCoreTests`](Tests/PaddockCoreTests): unit tests for the core
  library (Caddyfile generation, DNS messages, IPC, PHP resolution, path and
  port handling, the app model, and more).
- [`Tests/IntegrationTests`](Tests/IntegrationTests): end-to-end tests that
  start the real daemon, Caddy, PHP-FPM, the DNS responder and services. These
  need the bundled third-party binaries, so run `Scripts/fetch-vendor.sh`
  first.

To review the app's look without running it, render every screen to PNG in
light and dark:

```sh
swift run PaddockApp --snapshots dist/snapshots
```

## Repository layout

```
Sources/
  PaddockApp/     The menu-bar app (SwiftUI).
  PaddockCore/    The engine, daemon logic, services, tasks, web stack and IPC.
  paddock/        The `paddock` command-line tool (ArgumentParser subcommands).
  paddockd/       The background daemon.
  paddock-ports/  The C port helper: ports 80/443.
Tests/
  PaddockCoreTests/   Unit tests.
  IntegrationTests/   End-to-end tests.
  PaddockTestSupport/ Shared test helpers.
  FakeService/        A stand-in service for the service framework's tests.
Resources/        App icon, headline font, Info.plist, service recipes and the vendored router.
Scripts/          Fetch, build and bundle scripts; version lock file.
Vendor/           Fetched third-party binaries (gitignored).
docs/images/      The pictures in this README.
site/             Paddock's web page; Scripts/build-site.sh assembles it, GitHub Pages serves it.
Scripts/fixtures/ How the VarDumper test fixtures are made.
docs/superpowers/ Design documents and plans.
```

## License and third-party notices

Paddock is **proprietary software**, copyright © 2026 John Gowelle. The
compiled application is free to install and use. Redistribution, modification
and derivative works are not permitted. See [LICENSE](LICENSE).

The Paddock source is public for transparency only; no open-source license is
granted by its availability. Third-party components bundled with Paddock
(Caddy, PHP, Xdebug, Composer, the Valet router, swift-argument-parser, Sparkle, the
Bricolage Grotesque typeface, and the libraries inside Paddock's PHP builds) are licensed under their own terms. See
[THIRD-PARTY-NOTICES](THIRD-PARTY-NOTICES).

## Contributing

Paddock's source is public for transparency, not as open source. By submitting
a contribution you grant the owner the rights described in
[CONTRIBUTING.md](CONTRIBUTING.md). Please read it before opening a pull
request, and do not submit confidential, third-party, patented, or GPL/LGPL
code without prior written approval.

Found a problem or have an idea? [Open an issue](https://github.com/gowelle/paddock/issues/new/choose).
Please report security problems
[privately](https://github.com/gowelle/paddock/security/advisories/new).
