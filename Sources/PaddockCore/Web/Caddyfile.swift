import Foundation

/// Renders the Caddyfile: every request goes through the vendored Valet router over FastCGI,
/// and Valet's `X-Accel-Redirect` answers for static files are served by Caddy itself.
public enum Caddyfile {
    /// Prefix Valet puts after the leading "/" in `X-Accel-Redirect`
    /// (`VALET_STATIC_PREFIX` in Resources/router/server.php).
    static let valetStaticPrefix = "41c270e4-5535-4daa-b23e-c269744c2f45"

    /// The sites other devices may open through the LAN listener. Each is served on the two LAN sockets
    /// exactly as on this Mac's own: same names, same certificate, same proxy routes.
    public struct LANSharing: Equatable, Sendable {
        public var sites: [String]

        public init(sites: [String]) {
            self.sites = sites
        }
    }

    /// The object storage service's address for browsers: an HTTPS name that reaches its S3 port on this Mac.
    /// A page shown on another device cannot load `http://127.0.0.1:8333/…`, which there is the device itself.
    public struct StorageAddress: Equatable, Sendable {
        /// `storage.paddock.test`.
        public var host: String
        /// The S3 port on 127.0.0.1.
        public var port: Int

        public init(host: String, port: Int) {
            self.host = host
            self.port = port
        }

        /// The first label of the name under the sites' suffix. No folder can be named so: a site's folder
        /// named `paddock` owns `*.paddock.test`, and this exact name is matched before that wildcard.
        public static func host(tld: String) -> String { "storage.paddock.\(tld)" }
    }

    /// The name of Paddock's local certificate authority. Its root's common name starts with it; Caddy's
    /// default ("Caddy Local Authority") is shared with other Caddy-based tools, whose roots browsers
    /// could pick instead by name.
    public static let authorityName = "Paddock Local Authority"

    /// How long a site's certificate lasts. Caddy's own default is twelve hours, and a program that reads the
    /// certificate once when it starts (a dev server left running overnight) then serves an expired one.
    /// Caddy renews in the last third, so the file on disk always has at least thirty days left.
    public static let certificateLifetimeDays = 90
    /// How long the authority's intermediate lasts. A certificate never outlives the intermediate that signed
    /// it, so this is what lets one last `certificateLifetimeDays`; Caddy's default is seven days.
    public static let intermediateLifetimeDays = 365

    /// `namesAuthority: false` leaves Caddy's default CA names (tests only: it makes an old home).
    /// `proxies`: site name -> its approved routes (path prefix -> port on 127.0.0.1). A site with routes gets
    /// its own block(s) where each route is handled before the PHP router; every other site renders as without.
    public static func render(sites: [Site], defaultPHP: PHPVersion, paths: Paths,
                              settings: Settings, namesAuthority: Bool = true,
                              proxies: [String: [String: Int]] = [:], dumpsTo: Int? = nil,
                              lan: LANSharing? = nil, storage: StorageAddress? = nil) -> String {
        // With a listener for dumps, every PHP request is told to send its `dump()` output there
        // (`DumpDestination`): two FastCGI variables, which PHP shows a site as `$_SERVER` entries.
        let dumps = DumpDestination.environment(port: dumpsTo).sorted { $0.key < $1.key }
            .map { "\n            env \($0.key) \(quote($0.value))" }.joined()
        let serverPHP = Bundled.resources.appendingPathComponent("router/server.php").path
        let httpBind = quote("unix/" + paths.httpSocket.path)
        let httpsBind = quote("unix/" + paths.httpsSocket.path)
        let lanHTTPBind = quote("unix/" + paths.lanHTTPSocket.path)
        let lanHTTPSBind = quote("unix/" + paths.lanSocket.path)
        let shared = Set(lan?.sites ?? [])
        let pki = namesAuthority ? """

                pki {
                    ca local {
                        name \(quote(authorityName))
                        root_cn \(quote(authorityName + " - Root"))
                        intermediate_cn \(quote(authorityName + " - Intermediate"))
                        intermediate_lifetime \(intermediateLifetimeDays)d
                    }
                }
            """ : ""
        // Rendered only while a site is shared, so a Mac that shares nothing has the config it always had.
        let pinned = shared.isEmpty ? "" : """
        # The same, for a site served to other devices: the router serves that one folder or nothing.
        (paddock_php_only) {
            reverse_proxy "unix/{args[0]}" {
                transport fastcgi {
                    env SCRIPT_FILENAME \(quote(serverPHP))
                    env PADDOCK_ROUTER_HOME \(quote(paths.routerHome.path))
                    env PADDOCK_SITE_PATH "{args[1]}"\(dumps)
                }
                @accel header X-Accel-Redirect *
                handle_response @accel {
                    root * /
                    rewrite * {rp.header.X-Accel-Redirect}
                    uri strip_prefix /\(valetStaticPrefix)
                    file_server
                }
            }
        }


        """ + "\n"
        // Every certificate comes from Paddock's own authority. The lifetime is set here, once: a site that
        // is shared has two blocks, and Caddy refuses a name whose blocks each bring their own issuer.
        // Under Caddy's default authority (tests only) the intermediate lasts seven days, which a longer
        // certificate may not exceed, so those keep Caddy's default lifetime.
        let issuer = namesAuthority ? """
        cert_issuer internal {
                lifetime \(certificateLifetimeDays)d
            }
        """ : "local_certs"
        var out = """
        {
            admin \(quote("unix/" + paths.caddyAdminSocket.path))
            http_port \(settings.httpPort)
            https_port \(settings.httpsPort)
            \(issuer)
            skip_install_trust\(pki)
            auto_https disable_redirects
            storage file_system \(quote(paths.caddyData.path))
        }

        (paddock_php) {
            reverse_proxy "unix/{args[0]}" {
                transport fastcgi {
                    env SCRIPT_FILENAME \(quote(serverPHP))
                    env PADDOCK_ROUTER_HOME \(quote(paths.routerHome.path))\(dumps)
                }
                @accel header X-Accel-Redirect *
                handle_response @accel {
                    root * /
                    rewrite * {rp.header.X-Accel-Redirect}
                    uri strip_prefix /\(valetStaticPrefix)
                    file_server
                }
            }
        }

        \(pinned)# Every other host on the HTTP port, subdomains included (api.myapp.test). Only .test resolves
        # here, and the router picks the site from the host. Named site blocks below take precedence.
        # Caddy listens only on Unix sockets; the port helper forwards the HTTP and HTTPS ports to them.
        http:// {
            bind \(httpBind)
            import paddock_php \(quote(paths.fpmSocket(defaultPHP).path))
        }

        """

        // {host} carries no port, so a non-default HTTPS port has to be spelled out in the redirect.
        let httpsAuthority = settings.httpsPort == 443 ? "{host}" : "{host}:\(settings.httpsPort)"

        for site in sites.sorted(by: { $0.name < $1.name }) {
            let routes = proxyRoutes(proxies[site.name] ?? [:])
            let socket = quote(paths.fpmSocket(site.php).path)
            if site.secured || site.pinned || !routes.isEmpty {
                out += siteBlocks(site, routes: routes, php: "import paddock_php \(socket)",
                                  httpBind: httpBind, httpsBind: httpsBind, httpsAuthority: httpsAuthority)
            }
            // A shared site is served again on the LAN sockets: the same names, certificate and routes, but
            // the router is told the one folder it may serve. Its wildcard would otherwise let a device
            // reach another site whose folder is named under this one (admin.blog beside blog).
            if shared.contains(site.name) {
                out += siteBlocks(site, routes: routes,
                                  php: "import paddock_php_only \(socket) \(quote(site.path))",
                                  httpBind: lanHTTPBind, httpsBind: lanHTTPSBind, httpsAuthority: httpsAuthority)
            }
        }

        // A site whose own name is the storage name keeps it: two blocks for one name would be refused whole.
        if let storage, LANProxy.isHostName(storage.host), (1...65535).contains(storage.port),
           !sites.contains(where: { $0.host == storage.host }) {
            // Storage checks an address's signature against the host it was signed for, which is the loopback
            // address the app talks to. So it is told that host, whatever name the browser used.
            let upstream = "127.0.0.1:\(storage.port)"
            let proxy = """
            reverse_proxy \(upstream) {
                        header_up Host \(upstream)
                    }
            """
            out += """

            https://\(storage.host) {
                bind \(httpsBind)
                \(proxy)
            }

            http://\(storage.host) {
                bind \(httpBind)
                redir https://\(httpsAuthority){uri}
            }

            """
            if lan != nil {
                // Other devices may read one object at a time (a page's images and downloads), never write,
                // delete, or list a bucket: the path must name an object, and a listing has no object in it.
                out += """

                https://\(storage.host) {
                    bind \(lanHTTPSBind)
                    @read {
                        method GET HEAD
                        path_regexp ^/[^/]+/.*[^/]$
                    }
                    handle @read {
                        \(proxy)
                    }
                    respond \(quote(Messages.lanStorageReadOnly)) 405
                }

                http://\(storage.host) {
                    bind \(lanHTTPBind)
                    redir https://\(httpsAuthority){uri}
                }

                """
            }
        }

        if lan != nil {
            // Any other host asked of the LAN listener over plain HTTP: not a site, so not served.
            out += """

            http:// {
                bind \(lanHTTPBind)
                respond \(quote(Messages.lanNotShared)) 404
            }

            """
        }
        if sites.contains(where: { shared.contains($0.name) && $0.secured }) {
            // Caddy holds every secured site's certificate, so a device asking the LAN socket for a site
            // nobody shared would still complete the handshake. It gets the same refusal, never the site.
            out += """

            https:// {
                bind \(lanHTTPSBind)
                respond \(quote(Messages.lanNotShared)) 404
            }

            """
        }
        return out
    }

    static func htmlEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    /// One site's block(s) on a pair of sockets. `php` is the line that hands a request to the router.
    static func siteBlocks(_ site: Site, routes: [(prefix: String, port: Int)], php: String,
                           httpBind: String, httpsBind: String, httpsAuthority: String) -> String {
        let body = routes.isEmpty ? "    \(php)" : routed(routes, php: php)
        guard site.secured else {
            return """

            http://\(site.host), http://*.\(site.host) {
                bind \(httpBind)
            \(body)
            }

            """
        }
        return """

        https://\(site.host), https://*.\(site.host) {
            bind \(httpsBind)
        \(body)
        }

        http://\(site.host), http://*.\(site.host) {
            bind \(httpBind)
            redir https://\(httpsAuthority){uri}
        }

        """
    }

    /// A site's routes as rendered: only prefixes that pass the file's own rule (checked again here) and ports in
    /// 1024...65535, longest prefix first.
    static func proxyRoutes(_ routes: [String: Int]) -> [(prefix: String, port: Int)] {
        routes.filter { SiteTasksFile.isProxyPath($0.key) && SiteTasksFile.proxyPorts.contains($0.value) }
            .map { (prefix: $0.key, port: $0.value) }
            .sorted { $0.prefix.count != $1.prefix.count ? $0.prefix.count > $1.prefix.count : $0.prefix < $1.prefix }
    }

    /// Inside a site block (indented one level): each route as `handle "<p>/*"` and `handle "<p>"` to
    /// 127.0.0.1:<port> (the path kept as it is; websockets pass through), then the PHP router for everything
    /// else, then a short plain 502 for a route whose port nothing listens on.
    static func routed(_ routes: [(prefix: String, port: Int)], php: String) -> String {
        var lines: [String] = []
        for route in routes {
            for matcher in [route.prefix + "/*", route.prefix] {
                lines += ["    handle \(quote(matcher)) {", "        reverse_proxy 127.0.0.1:\(route.port)", "    }"]
            }
        }
        lines += ["    handle {", "        \(php)", "    }", "    handle_errors 502 {"]
        for (index, route) in routes.enumerated() {
            lines.append("        @proxy\(index) path \(quote(route.prefix)) \(quote(route.prefix + "/*"))")
            lines.append("        respond @proxy\(index) \(quote(Messages.nothingListening(port: route.port, prefix: route.prefix))) 502")
        }
        lines.append("    }")
        return lines.joined(separator: "\n")
    }

    /// Double-quoted Caddyfile token: backslash and quote escaped so it parses as one token.
    static func quote(_ s: String) -> String {
        let escaped = s.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }
}
