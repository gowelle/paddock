import Foundation

/// The files a device fetches from the LAN listener to set itself up, written by the daemon into one
/// folder and served as they are. `LANProxy.selfToken` stands where the listener's own address belongs.
public enum LANFiles {
    public static let setupPage = "index.html"
    public static let rules = "proxy.pac"
    public static let certificate = "paddock-ca.crt"
    /// The only names the listener serves.
    public static let served: Set<String> = [setupPage, rules, certificate]

    /// Writes the folder afresh for these shared hosts (`blog.test`). `rootCertificate` is the public
    /// root of Paddock's certificate authority; without one (no site is served over HTTPS yet) the
    /// certificate file is removed and the page leaves that step out.
    /// `devServers` is written beside them for the listener alone (`LANDevServers`); it is never served.
    /// `alsoProxied` are names a shared site's pages load from (object storage): they go through Paddock like
    /// the sites, and are not listed on the page as something to open.
    public static func write(hosts: [String], rootCertificate: URL?, to folder: URL,
                             devServers: LANDevServers = LANDevServers(), alsoProxied: [String] = []) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        let names = hosts.sorted()
        let certificate = rootCertificate.flatMap { try? Data(contentsOf: $0) }
        let target = folder.appendingPathComponent(Self.certificate)
        if let certificate {
            try certificate.write(to: target, options: .atomic)
        } else {
            try? fm.removeItem(at: target)
        }
        try Data(devServers.text.utf8)
            .write(to: folder.appendingPathComponent(LANDevServers.fileName), options: .atomic)
        try Data(pac(hosts: names + alsoProxied.sorted()).utf8).write(to: folder.appendingPathComponent(rules), options: .atomic)
        try Data(page(hosts: names, hasCertificate: certificate != nil).utf8)
            .write(to: folder.appendingPathComponent(setupPage), options: .atomic)
    }

    /// The proxy rules: the shared hosts and their subdomains go through Paddock, everything else
    /// connects as it would without it.
    static func pac(hosts: [String]) -> String {
        let tests = hosts.filter(LANProxy.isHostName).map { host in
            "host === \"\(host)\" || dnsDomainIs(host, \".\(host)\")"
        }
        let rule = tests.isEmpty ? "" : "  if (\(tests.joined(separator: " || "))) return \"PROXY \(LANProxy.selfToken)\";\n"
        return "function FindProxyForURL(url, host) {\n  host = host.toLowerCase();\n\(rule)  return \"DIRECT\";\n}\n"
    }

    static func page(hosts: [String], hasCertificate: Bool) -> String {
        let rulesURL = "http://\(LANProxy.selfToken)/\(rules)"
        let links = hosts.map { host in
            "<li><a href=\"https://\(Caddyfile.htmlEscape(host))/\">\(Caddyfile.htmlEscape(host))</a></li>"
        }.joined()
        let sites = hosts.isEmpty
            ? "<p>No sites are shared yet. Choose sites in Paddock on the Mac, under Devices.</p>"
            : "<p>Then open:</p><ul>\(links)</ul>"
        // Installing the certificate and trusting it are two places in iOS Settings; a device that has done
        // only the first refuses every site, so each is its own step.
        let certificateStep = hasCertificate ? """
            <li><a href="/\(certificate)">Install Paddock's certificate</a>.
            <p class="how"><b>iPhone and iPad:</b> open this page in Safari (other browsers can't install it),
            tap the link and Allow. Then Settings › General › VPN &amp; Device Management › tap the downloaded
            profile › Install.</p>
            <p class="how"><b>Android:</b> Settings › Security › Encryption &amp; credentials › Install a
            certificate › CA certificate, and pick the downloaded file.</p></li>
            <li><b>iPhone and iPad only: switch the certificate on.</b> Settings › General › About, scroll to
            the bottom › Certificate Trust Settings › switch on <b>Paddock Local Authority - Root</b>.
            <p class="how">Until this switch is on the sites won't open, even though the profile shows as
            installed.</p></li>
            """ : ""
        return """
            <!doctype html>
            <html lang="en"><meta charset="utf-8">
            <meta name="viewport" content="width=device-width,initial-scale=1">
            <title>Open Paddock sites on this device</title>
            <style>
            :root{--ground:#ECEEF2;--surface:#FFF;--line:#C6CCD5;--ink:#1F2329;--muted:#5F6876;--link:#1F4FA3;--accent:#2F6FD0}
            @media (prefers-color-scheme:dark){:root{--ground:#1E2126;--surface:#2A2E35;--line:#3D434C;--ink:#E8EBF0;
            --muted:#A3ACB9;--link:#8AB6FF;--accent:#3F7FE0}}
            *{box-sizing:border-box}
            body{font:17px/1.5 -apple-system,system-ui,sans-serif;background:var(--ground);color:var(--ink);
            max-width:36rem;margin:0 auto;padding:1.5rem 1rem 3rem;-webkit-text-size-adjust:100%}
            h1{font-size:1.5rem;line-height:1.2;margin:0 0 .5rem;font-weight:700;letter-spacing:-.01em}
            a{color:var(--link)}
            ol{list-style:none;counter-reset:step;padding:0;margin:1.25rem 0}
            ol>li{counter-increment:step;position:relative;background:var(--surface);border:1px solid var(--line);
            border-radius:4px;padding:.9rem 1rem .9rem 3.25rem;margin:.6rem 0}
            ol>li::before{content:counter(step);position:absolute;left:1rem;top:.9rem;width:1.5rem;height:1.5rem;
            border-radius:50%;background:var(--accent);color:#fff;font-size:.85rem;font-weight:600;line-height:1.5rem;
            text-align:center}
            ul{list-style:none;padding:0;margin:.6rem 0;background:var(--surface);border:1px solid var(--line);
            border-radius:4px}
            ul li{margin:0;border-top:1px solid var(--line)}ul li:first-child{border-top:0}
            ul a{display:block;padding:.8rem 1rem;font-weight:600;text-decoration:none}
            code{display:block;margin:.5rem 0 0;padding:.6rem .7rem;background:var(--ground);border:1px solid var(--line);
            border-radius:4px;font:.9rem/1.4 ui-monospace,Menlo,monospace;word-break:break-all;-webkit-user-select:all;
            user-select:all}
            .how{font-size:.9rem;color:var(--muted);margin:.5rem 0 0}.how b{color:var(--ink);font-weight:600}
            body>.how{margin:.75rem 0 0}
            </style>
            <h1>Open Paddock sites on this device</h1>
            <p>Do this once on each device, on the same Wi-Fi network as the Mac. The sites then open at the same
            addresses as on the Mac.</p>
            <ol>
            \(certificateStep)
            <li>Point this Wi-Fi network's proxy at Paddock, using this address:<code>\(rulesURL)</code>
            <p class="how"><b>iPhone and iPad:</b> Settings › Wi-Fi › the ⓘ beside this network › Configure
            Proxy › Automatic, and paste the address as the URL.</p>
            <p class="how"><b>Android:</b> Settings › Wi-Fi › this network › edit › Proxy › Auto-config, and
            paste the address as the PAC URL.</p>
            <p class="how">The setting belongs to this Wi-Fi network. On another network, or if the Mac's
            address changes, open this page again from Paddock and paste the new address.</p></li>
            </ol>
            \(sites)
            <p class="how">A site running its dev server (Vite) hot-reloads here too.</p>
            <p class="how">Only these sites go through the Mac. Everything else on this device connects as
            usual, also when the Mac is asleep or sharing is off.</p>
            </html>

            """
    }
}
