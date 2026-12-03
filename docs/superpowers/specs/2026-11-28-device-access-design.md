# Paddock — sites on your other devices (rework of network sharing)

Date: 2026-11-28
Status: built on branch `devices` (2026-11-28), not merged or released; see "As built"
Replaces: "Amendment: LAN sharing (2026-11-27)" in
`2026-11-21-paddock-ports-design.md`, shipped in 0.6.0 and withdrawn in 0.6.1

## Why this exists

0.6.0 served a shared site to the network as plain HTTP at
`http://site.paddock.local:8080`. A static page works that way. A real app
does not, because the device is looking at a different site from the one the
app was built to be. Measured against `shop` (Laravel, Inertia, Reverb):

- **Wrong name.** The app builds links, redirects and websocket addresses
  from `https://shop.test`. A phone at `shop.paddock.local:8080` is
  sent to a name it cannot open.
- **No HTTPS.** Secure cookies are not sent, so nobody stays logged in, and
  browser features that need a secure page (camera, location, service
  workers, clipboard) are off.
- **No proxy routes.** A site's own routes from `paddock.json` (Reverb on
  `/app`) were left off the network listener, so live updates were dead.
- **Port 8080** is the port Reverb uses by default, so the listener and a
  site task fought over it.

## The idea

The other device opens **the same address the Mac does**:
`https://site.test`. Same name, same certificate, same routes. Nothing in
the app or its `.env` changes, and nothing the app does can tell the two
apart.

To get there Paddock runs a small proxy that reaches only its own sites, and
the device's Wi-Fi setting points at a short rules file (a PAC file) that
sends shared sites to that proxy and everything else straight to the
internet as before.

## Proven before writing this

A throwaway prototype (TypeScript, 190 lines, not part of Paddock) ran on the
owner's Mac on port 8899 against the live `shop` site, reached over the
Mac's network address:

| Check | Result |
|---|---|
| `https://shop.test/` through the proxy, Paddock's root trusted | 200, certificate valid |
| Reverb websocket on `/app` through the proxy | 101 Switching Protocols |
| `www.shop.test` (subdomain) | 200 |
| `http://shop.test/` | 302 to `https://shop.test/` |
| `example.com`, `127.0.0.1:5432`, `shop.test:8025` | refused (403) |
| Rules file and root certificate download | served |

Not yet proven: a real phone. No tool here can change a phone's settings, so
that is the owner's switch-over check (see Testing).

## Goals

- A shared site opens on a phone, tablet or second computer at its real
  `https://site.test` address, logged in, with live updates working.
- Off by default. Only the sites the owner ticks are reachable.
- Setting up a device is two one-time steps, started by scanning a QR code.
- The proxy can reach shared sites and nothing else on the Mac or beyond it.
- Ports 80 and 443 stay loopback-only. Nothing new runs as root.

## Non-goals

- Reaching sites from outside the local network (a tunnel is a later stage).
- Changing a device's settings for it. iOS and Android do not allow that.
- A login on the proxy. As in 0.6.0, share only on a network you trust.

## Approaches considered

1. **Proxy plus rules file (picked).** Described here. No root, no DNS
   server, the app sees its real name.
2. **Keep 0.6.0's own names and port, add HTTPS.** Still the wrong name, so
   links, cookies and websockets still break. Rejected: fixes one of four
   problems.
3. **Answer `.test` for the whole network.** Paddock runs a DNS server on
   port 53 and listens on 80/443 on every interface, and each device's DNS
   is pointed at the Mac. Needs root for both ports, reverses the
   loopback-only decision in the ports design, and a sleeping Mac breaks
   the device's whole internet connection. Rejected.
4. **Public tunnel.** Works anywhere, but the site gets a different public
   name, so it has the wrong-name problem again and puts a development
   site on the internet. A separate feature, not this one.

## Design

### The pieces

- **A third Caddy socket, `run/devices.sock`** (owner-only). On it Caddy
  renders only the ticked sites, each as the same HTTPS site block it has
  on `https.sock`, including that site's own proxy routes. Unticked sites
  have no block there, so they cannot be reached whatever the proxy is
  asked. A second block on a fourth socket is not needed for HTTP: plain
  `http://site.test` asked of the proxy is answered with a redirect to
  HTTPS by the proxy itself.
- **`paddock-devices`, the proxy.** A small program the daemon supervises,
  listening on every interface on one high port. It does three things:
  1. `CONNECT name.test:443`: checks the name ends in `.test` and the port
     is 443, then copies bytes to and from `devices.sock`. Anything else is
     refused. It never opens a network connection of its own.
  2. Serves the files in one folder the daemon writes (`run/devices/`): the
     setup page, the rules file, the root certificate, an Apple profile.
  3. Refuses everything else.
  It reads no state and holds no list of sites. Caddy decides which sites
  exist; the daemon writes the files. This keeps it small enough to review
  line by line, like `paddock-ports`.
- **The rules file** lists the ticked sites by name and returns the proxy
  for those hosts and `DIRECT` for everything else. If the Mac is asleep
  or sharing is off, the device's other traffic is untouched.
- **The setup page** (`http://<mac>:<port>/`) walks through the two steps
  for iPhone and Android and links the shared sites. The app shows a QR
  code for it, and the menu gains **Copy Device Setup Link**.

### The certificate

The device has to trust Paddock's root certificate once. The setup page
serves the public certificate only (`root.crt`), and the same thing wrapped
as an Apple configuration profile. The root's private key never leaves the
Mac and is never served.

### Addresses and the port

- The port is chosen once (8899 first, then the next free one up to 8919),
  saved, and never 8080. It has to stay put because the device stores it.
- The setup link uses the Mac's own Bonjour name (`My-Mac.local`) so it
  survives the router handing the Mac a new address; the numeric address
  is shown beside it for devices that cannot resolve that name. The rules
  file names the proxy by whichever of the two the device used to fetch it.
- 0.6.0's `site.paddock.local` names, the mDNS advertiser and patch 5 to
  the vendored router are not brought back. No site needs a second name.

### What comes back from 0.6.0, and what does not

Back, mostly as written: the master switch and per-site tick in state, the
Settings › Sites controls, the QR view, port choosing and saving, address
discovery, the supervised-listener lifecycle in the engine, the Doctor rows,
the Logs entry, `status` reporting.

Not back: `LAN.domain`, `MDNSAdvertiser`, `LANPublisher`, the router patch,
the plain-HTTP site blocks, the `lan` form of `paddock-ports` (it returns to
loopback-only forms).

Command line: `paddock devices on | off | share <site> | unshare <site>`,
and `paddock status` shows the setup link.

### Why this is safe

- The proxy can only reach one Unix socket, and Caddy serves only ticked
  sites on it. Services, Mailpit, databases, dumps and the control socket
  have no route.
- It is not an open proxy: it never dials a host, so it cannot be used to
  reach the internet or anything else on the network.
- It runs as the owner's user, on a high port, and only while the switch
  is on.
- A device that has not installed the certificate gets a certificate
  warning, not the site.

## As built

Where the build differs from the design above:

- **The proxy is `paddockd lan-proxy`,** a second process of the daemon's own
  program, not a new `paddock-devices` binary. Nothing new is bundled or
  signed, and `paddock-ports` is byte-for-byte the 0.6.1 helper, so an
  update asks for no password.
- **Shared sites are not rendered a second time.** Each shared site's
  existing block gains a second `bind`, so `lan.sock` (HTTPS) and
  `lan-http.sock` (plain HTTP) serve the very same block as the Mac's own
  sockets. Each LAN socket has a catch-all that answers 404 for any other
  host; without the HTTPS one Caddy answered an unshared secured site with
  an empty 200, because it holds every site's certificate.
- **Names kept from 0.6.0:** `paddock lan …`, the state keys and the
  **Share sites on this network** switch. The menu item is now **Copy
  Device Setup Link**.
- **No Apple profile yet.** The setup page serves the root as
  `paddock-ca.crt`, which iOS installs as a profile by itself.
- **The setup link uses the numeric address** `status` reports. The Bonjour
  name is not offered yet; the rules file names the proxy by whatever host
  the device fetched it from, so either would work.

## Testing

- Unit: the rules file text, the setup page, the Caddy config for
  `devices.sock`, state and messages.
- Integration, scratch home and free high ports only: a site through the
  proxy over HTTPS; a site's proxy route (websocket upgrade); an unticked
  site refused; a non-`.test` host, another port and a loopback address
  refused; plain HTTP redirected; sharing off closes the port; the proxy
  survives a Caddy restart.
- Owner switch-over check, once: one iPhone and one Android phone, from QR
  scan to a logged-in page with live updates.

## Dev server hot reload (built 2026-11-28)

A page served in dev mode loads its scripts from the address in the site's
`public/hot`, by default a loopback address a device cannot reach. Two
additions make that address the site's own:

- **The certificate.** Laravel's Vite plugin already looks for a Valet
  folder (`~/.config/valet`: `config.json` with the suffix,
  `Certificates/<host>.crt` and `.key`) and, finding one, serves HTTPS on
  `<folder>.<suffix>`. While sharing is on Paddock keeps that folder for the
  shared, secured sites, as links to the certificates Caddy renews. So
  `vite` announces `https://site.test:5173` with no change to the project.
  The folder carries a `.paddock` marker; one Paddock did not make is never
  touched, and it is removed when sharing is turned off. Other homes
  (tests) use `<home>/valet-compat`.
- **The port.** `CONNECT site.test:<port>` for a port that is not a site
  port is allowed only when a shared site's `public/hot`, read at that
  moment, names that very host and port. The listener then copies to that
  port on loopback. Ports below 1024, the listener's own, Paddock's, every
  service's, the dumps port and site-task routes are refused whatever the
  file says.

Hardening from an independent review before release (2026-11-28):

- **One folder per LAN block.** A shared site's wildcard (`*.blog.test`)
  reached the router, which picks the folder from the host name, so an
  unshared folder named `admin.blog` was served. Shared sites are now
  rendered again on the LAN sockets with `PADDOCK_SITE_PATH` set, and the
  router (patch 5) answers 404 for any other folder. This Mac's own blocks
  are unchanged.
- **The hot file is a claim, checked.** The port is opened only when every
  program listening on it was started in the site's folder, so a stale hot
  file or a port another program holds opens nothing.
- **Time limits.** The request head has one total deadline; a tunnel quiet
  both ways for 15 minutes, or half-closed for 30 seconds, is closed; a
  write blocks at most 60 seconds; one address holds at most 96 of the 512
  connections.
- **The certificate folder.** Paddock removes only links that point into
  Caddy's storage, its marker and its own `config.json`, never follows a
  linked `Certificates`, and stops managing the folder once `config.json`
  is no longer the one it wrote.
- **Reserved ports** include every site's task routes, not only shared sites'.

Known limits: the site's folder name must be its site name (the plugin
derives the host from the folder); Vite reads the certificate at start, so a
dev server running past the certificate's life needs a restart. Since 1.1.0
that life is ninety days, renewed in the last thirty (it was twelve hours,
which a dev server left running overnight outlived).

## Later

- **Away from the network.** A tunnel, as its own stage.

## Open

1. The feature's name in the app and CLI: "devices" (this draft) or keep
   "Share sites on this network" and `paddock lan`.
2. Whether hot reload on the device is wanted in the first version.
