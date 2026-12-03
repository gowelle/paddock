import XCTest
@testable import PaddockCore

final class CaddyfileTests: XCTestCase {
    private let v84 = PHPVersion("8.4")!
    private let v83 = PHPVersion("8.3")!
    private let paths = Paths(home: URL(fileURLWithPath: "/h/Paddock", isDirectory: true))

    private func site(_ name: String, secured: Bool = false, pinned: Bool = false,
                      php: PHPVersion? = nil) -> Site {
        Site(name: name, path: "/s/\(name)", kind: .parked, secured: secured,
             php: php ?? v84, pinned: pinned)
    }

    private func render(_ sites: [Site], paths: Paths? = nil) -> String {
        var settings = Settings()
        settings.httpPort = 18080
        settings.httpsPort = 18443
        return Caddyfile.render(sites: sites, defaultPHP: v84, paths: paths ?? self.paths,
                                settings: settings)
    }

    private func render(storage: Caddyfile.StorageAddress?, sites: [Site] = [], lan: Caddyfile.LANSharing? = nil) -> String {
        Caddyfile.render(sites: sites, defaultPHP: v84, paths: paths, settings: Settings(), lan: lan, storage: storage)
    }

    private let storage = Caddyfile.StorageAddress(host: "storage.paddock.test", port: 8333)

    /// Object storage gets an HTTPS name on this Mac, and is told the loopback host its addresses are signed for.
    func testObjectStorageIsServedAtItsOwnNameWithTheHostItsSignaturesWereMadeFor() {
        XCTAssertFalse(render(storage: nil).contains("storage.paddock.test"), "no storage service, no block")
        let text = render(storage: storage)
        XCTAssertTrue(text.contains("https://storage.paddock.test {\n    bind \"unix//h/Paddock/run/https.sock\"\n    reverse_proxy 127.0.0.1:8333 {"))
        XCTAssertTrue(text.contains("header_up Host 127.0.0.1:8333"))
        XCTAssertTrue(text.contains("http://storage.paddock.test {\n    bind \"unix//h/Paddock/run/http.sock\"\n    redir https://{host}{uri}"))
        // Not sharing: nothing of it on the sockets other devices reach.
        XCTAssertFalse(text.contains("lan.sock"))
        XCTAssertEqual(text.components(separatedBy: "https://storage.paddock.test {").count, 2)
    }

    /// While sites are shared, other devices can read single objects and nothing else.
    func testOtherDevicesCanOnlyReadSingleObjectsFromStorage() {
        let text = render(storage: storage, sites: [site("blog", secured: true)], lan: .init(sites: ["blog"]))
        let blocks = text.components(separatedBy: "https://storage.paddock.test {")
        XCTAssertEqual(blocks.count, 3, "this Mac's block and the one for other devices")
        let lan = blocks[2].components(separatedBy: "\n}\n")[0]
        XCTAssertTrue(lan.contains("bind \"unix//h/Paddock/run/lan.sock\""))
        XCTAssertTrue(lan.contains("method GET HEAD"))
        XCTAssertTrue(lan.contains("path_regexp ^/[^/]+/.*[^/]$"))
        XCTAssertTrue(lan.contains("header_up Host 127.0.0.1:8333"))
        XCTAssertTrue(lan.contains("respond \"Other devices can read from object storage, not change it.\\n\" 405")
                      || lan.contains("405"))
    }

    /// A folder that already has the storage name keeps it; the config never holds two blocks for one name.
    func testASiteWithTheStorageNameKeepsIt() {
        let text = render(storage: storage, sites: [site("storage.paddock", secured: true)])
        XCTAssertFalse(text.contains("reverse_proxy 127.0.0.1:8333"))
        XCTAssertFalse(render(storage: .init(host: "bad host", port: 8333)).contains("8333"))
        XCTAssertFalse(render(storage: .init(host: "storage.paddock.test", port: 0)).contains("reverse_proxy 127.0.0.1"))
    }

    /// With a listener for dumps, every PHP request carries the two variables VarDumper reads; without one,
    /// neither appears, so `dump()` shows in the page as it always did.
    func testPHPIsToldWhereDumpsGoOnlyWhileSomethingListens() {
        var settings = Settings()
        settings.httpPort = 18080
        settings.httpsPort = 18443
        let none = Caddyfile.render(sites: [site("blog", secured: true)], defaultPHP: v84, paths: paths, settings: settings)
        XCTAssertFalse(none.contains("VAR_DUMPER"))
        let listening = Caddyfile.render(sites: [site("blog", secured: true)], defaultPHP: v84, paths: paths,
                                         settings: settings, dumpsTo: 9912)
        XCTAssertTrue(listening.contains("env VAR_DUMPER_FORMAT \"server\""))
        XCTAssertTrue(listening.contains("env VAR_DUMPER_SERVER \"127.0.0.1:9912\""))
        // Once, in the snippet every site's PHP goes through.
        XCTAssertEqual(listening.components(separatedBy: "VAR_DUMPER_SERVER").count, 2)
        let unusable = Caddyfile.render(sites: [], defaultPHP: v84, paths: paths, settings: settings, dumpsTo: 80)
        XCTAssertFalse(unusable.contains("VAR_DUMPER"), "not a port dumps are sent to")
    }

    func testGlobalBlock() {
        let out = render([])
        XCTAssertTrue(out.contains("admin \"unix//h/Paddock/run/caddy-admin.sock\""))
        XCTAssertTrue(out.contains("http_port 18080"))
        XCTAssertTrue(out.contains("https_port 18443"))
        // Caddy listens only on Unix sockets; the global ports stay for URLs and redirects.
        XCTAssertFalse(out.contains("default_bind"))
        XCTAssertFalse(out.contains("127.0.0.1"))
        XCTAssertTrue(out.contains("cert_issuer internal {"))
        XCTAssertTrue(out.contains("skip_install_trust"))
        XCTAssertTrue(out.contains("auto_https disable_redirects"))
        XCTAssertTrue(out.contains("storage file_system \"/h/Paddock/caddy\""))
    }

    /// Caddy's default CA names collide with other Caddy-based tools' roots in the keychain, so
    /// Paddock names its own.
    func testGlobalBlockNamesPaddocksCertificateAuthority() {
        let out = render([])
        XCTAssertTrue(out.contains("""
                pki {
                    ca local {
                        name "Paddock Local Authority"
                        root_cn "Paddock Local Authority - Root"
                        intermediate_cn "Paddock Local Authority - Intermediate"
                        intermediate_lifetime 365d
                    }
                }
            """), out)
        // Inside the global options block, before the first snippet.
        let pki = try! XCTUnwrap(out.range(of: "pki {"))
        XCTAssertLessThan(pki.lowerBound, try! XCTUnwrap(out.range(of: "(paddock_php)")).lowerBound)
        XCTAssertEqual(Caddyfile.authorityName, "Paddock Local Authority")
    }

    func testTestHookRendersCaddysDefaultAuthority() {
        var settings = Settings()
        settings.httpPort = 18080
        settings.httpsPort = 18443
        let out = Caddyfile.render(sites: [], defaultPHP: v84, paths: paths, settings: settings,
                                   namesAuthority: false)
        XCTAssertFalse(out.contains("pki"))
        XCTAssertTrue(out.contains("local_certs"))
    }

    func testSnippetCarriesRouterEnvAndStaticPrefix() {
        let out = render([])
        XCTAssertTrue(out.contains("env PADDOCK_ROUTER_HOME \"/h/Paddock/config/valet\""))
        XCTAssertTrue(out.contains("router/server.php\""))
        XCTAssertTrue(out.contains("uri strip_prefix /41c270e4-5535-4daa-b23e-c269744c2f45"))
    }

    func testCatchAllServesEveryOtherHostWithTheDefaultVersion() {
        let out = render([])
        // Every host on the HTTP port, so subdomains (api.myapp.test) reach the router too.
        XCTAssertTrue(out.contains("http:// {\n    bind \"unix//h/Paddock/run/http.sock\"\n"
            + "    import paddock_php \"/h/Paddock/run/php-8.4.sock\"\n}"))
        XCTAssertFalse(out.contains("*.test"))
    }

    func testPinnedSiteGetsOwnBlock() {
        let out = render([site("blog", pinned: true, php: v83)])
        XCTAssertTrue(out.contains(
            "http://blog.test, http://*.blog.test {\n    bind \"unix//h/Paddock/run/http.sock\"\n"
            + "    import paddock_php \"/h/Paddock/run/php-8.3.sock\"\n}"))
    }

    /// Caddy's defaults (twelve hours, under a seven-day intermediate) leave a dev server that read its
    /// certificate at start serving an expired one by morning.
    func testCertificatesLastNinetyDaysUnderAnIntermediateThatOutlivesThem() {
        let out = render([site("shop", secured: true)])
        XCTAssertTrue(out.contains("    cert_issuer internal {\n        lifetime 90d\n    }\n    skip_install_trust"), out)
        XCTAssertTrue(out.contains("intermediate_cn \"Paddock Local Authority - Intermediate\"\n"
            + "            intermediate_lifetime 365d\n"), out)
        XCTAssertGreaterThan(Caddyfile.intermediateLifetimeDays, Caddyfile.certificateLifetimeDays)
        // Set once, for every name: a shared site has two blocks, and Caddy refuses a name whose blocks
        // each bring their own issuer.
        XCTAssertFalse(out.contains("tls "), out)
        // Under Caddy's default authority the intermediate lasts seven days; a longer certificate is refused.
        let old = Caddyfile.render(sites: [site("shop", secured: true)], defaultPHP: PHPVersion("8.4")!,
                                   paths: Paths(home: URL(fileURLWithPath: "/h/Paddock")), settings: Settings(),
                                   namesAuthority: false)
        XCTAssertTrue(old.contains("    local_certs\n    skip_install_trust"), old)
        XCTAssertFalse(old.contains("lifetime"), old)
    }

    func testSecuredSiteGetsHttpsAndRedirect() {
        let out = render([site("shop", secured: true, pinned: true, php: v83)])
        XCTAssertTrue(out.contains("https://shop.test, https://*.shop.test {\n"
            + "    bind \"unix//h/Paddock/run/https.sock\"\n"
            + "    import paddock_php \"/h/Paddock/run/php-8.3.sock\"\n}"))
        XCTAssertTrue(out.contains("http://shop.test, http://*.shop.test {\n    bind \"unix//h/Paddock/run/http.sock\"\n"
            + "    redir https://{host}:18443{uri}\n}"))
    }

    func testRedirectOmitsPortOnDefaultHttpsPort() {
        var settings = Settings()
        settings.httpsPort = 443
        let out = Caddyfile.render(sites: [site("shop", secured: true)], defaultPHP: v84, paths: paths,
                                   settings: settings)
        XCTAssertTrue(out.contains("http://shop.test, http://*.shop.test {\n    bind \"unix//h/Paddock/run/http.sock\"\n"
            + "    redir https://{host}{uri}\n}"))
    }

    func testPlainSiteHasNoBlock() {
        let out = render([site("plain")])
        XCTAssertFalse(out.contains("plain.test"))
    }

    func testOutputIndependentOfInputOrder() {
        let a = site("a", pinned: true, php: v83)
        let b = site("b", secured: true)
        let c = site("c", pinned: true)
        XCTAssertEqual(render([a, b, c]), render([c, a, b]))
        XCTAssertEqual(render([a, b, c]), render([b, c, a]))
    }

    func testPathsWithSpacesAndQuotesAreQuoted() {
        let spaced = Paths(home: URL(fileURLWithPath: "/Users/x/Library/Application Support/Paddock",
                                     isDirectory: true))
        let out = render([site("s", secured: true)], paths: spaced)
        XCTAssertTrue(out.contains("admin \"unix//Users/x/Library/Application Support/Paddock/run/caddy-admin.sock\""))
        XCTAssertTrue(out.contains("storage file_system \"/Users/x/Library/Application Support/Paddock/caddy\""))
        XCTAssertTrue(out.contains("env PADDOCK_ROUTER_HOME \"/Users/x/Library/Application Support/Paddock/config/valet\""))
        XCTAssertTrue(out.contains("import paddock_php \"/Users/x/Library/Application Support/Paddock/run/php-8.4.sock\""))
        XCTAssertTrue(out.contains("bind \"unix//Users/x/Library/Application Support/Paddock/run/http.sock\""))
        XCTAssertTrue(out.contains("bind \"unix//Users/x/Library/Application Support/Paddock/run/https.sock\""))
        XCTAssertEqual(Caddyfile.quote("a\"b\\c"), "\"a\\\"b\\\\c\"")
    }

    func testEverySiteBlockBindsItsUnixSocket() {
        let out = render([site("plain"), site("blog", pinned: true, php: v83), site("shop", secured: true)])
        // Catch-all, pinned blog, and shop's HTTP redirect on the HTTP socket; shop's HTTPS on the HTTPS socket.
        XCTAssertEqual(out.components(separatedBy: "bind \"unix//h/Paddock/run/http.sock\"").count - 1, 3)
        XCTAssertEqual(out.components(separatedBy: "bind \"unix//h/Paddock/run/https.sock\"").count - 1, 1)
        XCTAssertEqual(out.components(separatedBy: "bind ").count - 1, 4, out)
    }

    // MARK: - LAN

    private func render(_ sites: [Site], lan: Caddyfile.LANSharing?) -> String {
        var settings = Settings()
        settings.httpPort = 18080
        settings.httpsPort = 18443
        return Caddyfile.render(sites: sites, defaultPHP: v84, paths: paths, settings: settings, lan: lan)
    }

    /// A shared site is served again on the two LAN sockets: same names, same certificate, HTTPS and all,
    /// with the router pinned to that site's folder.
    func testSharedSitesAreAlsoServedOnTheLanSocketsPinnedToTheirFolder() {
        let out = render([site("blog", pinned: true, php: v83), site("shop", secured: true), site("plain")],
                         lan: Caddyfile.LANSharing(sites: ["blog", "shop"]))
        XCTAssertTrue(out.contains("""
        https://shop.test, https://*.shop.test {
            bind "unix//h/Paddock/run/lan.sock"
            import paddock_php_only "/h/Paddock/run/php-8.4.sock" "/s/shop"
        }

        http://shop.test, http://*.shop.test {
            bind "unix//h/Paddock/run/lan-http.sock"
            redir https://{host}:18443{uri}
        }
        """), out)
        XCTAssertTrue(out.contains("""
        http://blog.test, http://*.blog.test {
            bind "unix//h/Paddock/run/lan-http.sock"
            import paddock_php_only "/h/Paddock/run/php-8.3.sock" "/s/blog"
        }
        """), out)
        // This Mac's own blocks are untouched by sharing.
        XCTAssertTrue(out.contains("""
        https://shop.test, https://*.shop.test {
            bind "unix//h/Paddock/run/https.sock"
            import paddock_php "/h/Paddock/run/php-8.4.sock"
        }
        """), out)
        XCTAssertFalse(out.contains("plain.test"), "a site nobody shared gets no block, so no LAN socket")
        XCTAssertFalse(out.contains("paddock.local"), "sites keep their own names on the network")
        XCTAssertTrue(out.contains("""
        https:// {
            bind "unix//h/Paddock/run/lan.sock"
            respond "This site isn't shared from Paddock." 404
        }
        """), out)
    }

    /// The pinned snippet tells the router the one folder it may serve.
    func testThePinnedSnippetPassesTheSiteFolderToTheRouter() {
        let out = render([site("blog", secured: true)], lan: Caddyfile.LANSharing(sites: ["blog"]))
        guard let start = out.range(of: "(paddock_php_only) {") else { return XCTFail(out) }
        let snippet = out[start.lowerBound...].prefix(600)
        XCTAssertTrue(snippet.contains("env PADDOCK_SITE_PATH \"{args[1]}\""), String(snippet))
    }

    /// A plain site with no block of its own on this Mac still gets one on the LAN socket.
    func testASharedPlainSiteGetsItsOwnLanBlock() {
        let out = render([site("plain")], lan: Caddyfile.LANSharing(sites: ["plain"]))
        XCTAssertTrue(out.contains("""
        http://plain.test, http://*.plain.test {
            bind "unix//h/Paddock/run/lan-http.sock"
            import paddock_php_only "/h/Paddock/run/php-8.4.sock" "/s/plain"
        }
        """), out)
    }

    /// The site's own routes (Reverb on /app) are part of the site, so a device gets them too.
    func testASharedSiteKeepsItsProxyRoutesOnTheLan() {
        var settings = Settings()
        settings.httpPort = 18080
        settings.httpsPort = 18443
        let out = Caddyfile.render(sites: [site("blog", secured: true)], defaultPHP: v84, paths: paths,
                                   settings: settings, proxies: ["blog": ["/app": 9000]],
                                   lan: Caddyfile.LANSharing(sites: ["blog"]))
        guard let start = out.range(of: "bind \"unix//h/Paddock/run/lan.sock\"") else { return XCTFail(out) }
        let block = out[start.lowerBound...].prefix(700)
        XCTAssertTrue(block.contains("reverse_proxy 127.0.0.1:9000"), String(block))
        XCTAssertTrue(block.contains("import paddock_php_only \"/h/Paddock/run/php-8.4.sock\" \"/s/blog\""), String(block))
    }

    /// Anything that is not a shared site gets a short refusal on the LAN's plain-HTTP socket, never a site.
    func testOtherHostsAreRefusedOnTheLan() {
        let out = render([site("blog")], lan: Caddyfile.LANSharing(sites: []))
        XCTAssertTrue(out.contains("""
        http:// {
            bind "unix//h/Paddock/run/lan-http.sock"
            respond "This site isn't shared from Paddock." 404
        }
        """), out)
        XCTAssertFalse(out.contains("run/lan.sock"), "nothing is served over HTTPS until a secured site is shared")
    }

    func testWithoutTheMasterSwitchNothingIsRenderedForTheLan() {
        let out = render([site("blog", secured: true)], lan: nil)
        XCTAssertFalse(out.contains("lan.sock"))
        XCTAssertFalse(out.contains("lan-http.sock"))
    }

    // MARK: - Proxy routes

    private func render(_ sites: [Site], proxies: [String: [String: Int]]) -> String {
        var settings = Settings()
        settings.httpPort = 18080
        settings.httpsPort = 18443
        return Caddyfile.render(sites: sites, defaultPHP: v84, paths: paths, settings: settings, proxies: proxies)
    }

    func testASecuredSiteProxiesOverHTTPSBeforeItsPHP() {
        let out = render([site("shop", secured: true, pinned: true, php: v83)],
                         proxies: ["shop": ["/app": 8080, "/app/admin": 9000]])
        XCTAssertTrue(out.contains("""
        https://shop.test, https://*.shop.test {
            bind "unix//h/Paddock/run/https.sock"
            handle "/app/admin/*" {
                reverse_proxy 127.0.0.1:9000
            }
            handle "/app/admin" {
                reverse_proxy 127.0.0.1:9000
            }
            handle "/app/*" {
                reverse_proxy 127.0.0.1:8080
            }
            handle "/app" {
                reverse_proxy 127.0.0.1:8080
            }
            handle {
                import paddock_php "/h/Paddock/run/php-8.3.sock"
            }
            handle_errors 502 {
                @proxy0 path "/app/admin" "/app/admin/*"
                respond @proxy0 "Paddock: nothing is listening on port 9000 for /app/admin (is the task running?)" 502
                @proxy1 path "/app" "/app/*"
                respond @proxy1 "Paddock: nothing is listening on port 8080 for /app (is the task running?)" 502
            }
        }
        """), out)
        XCTAssertTrue(out.contains("http://shop.test, http://*.shop.test {\n    bind \"unix//h/Paddock/run/http.sock\"\n"
            + "    redir https://{host}:18443{uri}\n}"), "a secured site's HTTP still redirects: it proxies over HTTPS only")
    }

    func testAnUnsecuredSiteGetsItsOwnHTTPBlock() {
        let out = render([site("blog")], proxies: ["blog": ["/ws": 6001]])
        XCTAssertTrue(out.contains("""
        http://blog.test, http://*.blog.test {
            bind "unix//h/Paddock/run/http.sock"
            handle "/ws/*" {
                reverse_proxy 127.0.0.1:6001
            }
            handle "/ws" {
                reverse_proxy 127.0.0.1:6001
            }
            handle {
                import paddock_php "/h/Paddock/run/php-8.4.sock"
            }
            handle_errors 502 {
                @proxy0 path "/ws" "/ws/*"
                respond @proxy0 "Paddock: nothing is listening on port 6001 for /ws (is the task running?)" 502
            }
        }
        """), out)
        XCTAssertFalse(out.contains("https://blog.test"))
    }

    /// A site without routes, and every config without any, renders exactly as before.
    func testNoRoutesRendersAsBefore() {
        let sites = [site("plain"), site("blog", pinned: true, php: v83), site("shop", secured: true)]
        XCTAssertEqual(render(sites, proxies: [:]), render(sites))
        XCTAssertEqual(render(sites, proxies: ["shop": [:], "gone": ["/x": 9000]]), render(sites),
                       "empty routes, and routes of a site that isn't served, change nothing")
    }

    /// Routes are validated before they get here; the renderer checks every prefix again (one that doesn't pass
    /// the file's rule is left out, its site rendering as if it had no routes) and quotes those it keeps, and
    /// builds every target from a number: nothing from a file can become a directive.
    func testAHostilePrefixNeverReachesTheConfig() {
        let hostile = ["/a\" {\n respond hacked\n}", "/{path}", "/a b", "/*", "/x\\"]
        for prefix in hostile {
            let out = render([site("shop")], proxies: ["shop": [prefix: 8080]])
            XCTAssertEqual(out, render([site("shop")]), prefix)
            XCTAssertFalse(out.contains("hacked"))
        }
        let mixed = render([site("shop")], proxies: ["shop": ["/ok": 8080, "/a\" {\n respond hacked\n}": 9000]])
        XCTAssertTrue(mixed.contains(#"handle "/ok/*" {"#))
        XCTAssertFalse(mixed.contains("hacked"))
        XCTAssertFalse(mixed.contains("9000"))
    }
}
