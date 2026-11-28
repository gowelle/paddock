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
    public static func write(hosts: [String], rootCertificate: URL?, to folder: URL,
                             devServers: LANDevServers = LANDevServers()) throws {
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
        try Data(pac(hosts: names).utf8).write(to: folder.appendingPathComponent(rules), options: .atomic)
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
            ? "<p>No sites are shared yet. Choose sites in Paddock's settings on the Mac.</p>"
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
            body{font:17px/1.5 -apple-system,system-ui,sans-serif;max-width:34rem;margin:2rem auto;padding:0 1rem}
            code{background:#8882;padding:.1em .35em;border-radius:4px;word-break:break-all}
            li{margin:.8em 0}.how{font-size:.9em;opacity:.8;margin:.4em 0}
            @media (prefers-color-scheme:dark){body{background:#111;color:#eee}a{color:#8ab4f8}}
            </style>
            <h1>Open Paddock sites on this device</h1>
            <p>Do this once on each device, on the same Wi-Fi network as the Mac. The sites then open at the same
            addresses as on the Mac.</p>
            <ol>
            \(certificateStep)
            <li>Point this Wi-Fi network's proxy at Paddock, using this address:<br><code>\(rulesURL)</code>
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
