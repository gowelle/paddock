import XCTest
@testable import PaddockCore

/// What the LAN listener agrees to do with a request, decided before any byte is copied.
final class LANProxyTests: XCTestCase {
    private let configuration = LANProxy.Configuration(
        port: 8899, tld: "test", httpPort: 80, httpsPort: 443,
        httpSocket: "/h/run/lan-http.sock", httpsSocket: "/h/run/lan.sock",
        files: URL(fileURLWithPath: "/h/run/lan", isDirectory: true))

    private func route(_ head: String) -> LANProxy.Route? {
        LANProxy.Request(head: Array((head + "\r\n\r\n").utf8)).map { LANProxy.route($0, configuration: configuration) }
    }

    private var refused: LANProxy.Route { .refused(status: "403 Forbidden", text: LANProxy.notShared) }

    func testASiteNameOnTheSitePortsIsTunnelledToCaddy() {
        XCTAssertEqual(route("CONNECT blog.test:443 HTTP/1.1\r\nHost: blog.test:443"), .tunnel("/h/run/lan.sock"))
        XCTAssertEqual(route("CONNECT API.Blog.Test:443 HTTP/1.1"), .tunnel("/h/run/lan.sock"))
        XCTAssertEqual(route("CONNECT blog.test:80 HTTP/1.1"), .tunnel("/h/run/lan-http.sock"))
    }

    func testEverythingElseIsRefused() {
        for target in ["example.com:443", "127.0.0.1:443", "localhost:443", "127.0.0.1:5432", "blog.test:8025",
                       "blog.test:22", "test:443", ".test:443", "blog.test.evil.com:443", "blogtest:443",
                       "[::1]:443", "blog.test", "blog.test:443:80", "blog.test:0", "blog.test:99999",
                       "blog.test@evil.com:443", "blog%2etest:443", "192.168.1.1:80"] {
            XCTAssertEqual(route("CONNECT \(target) HTTP/1.1"), refused, target)
        }
        for target in ["http://example.com/", "http://127.0.0.1/", "http://blog.test:8025/", "https://blog.test/",
                       "http://user@blog.test/", "http://blog.test.evil.com/", "ftp://blog.test/"] {
            XCTAssertEqual(route("GET \(target) HTTP/1.1"), refused, target)
        }
    }

    /// A port that is not a site port is opened only when a shared site's dev server is announced there.
    func testADevServerPortIsDialledOnlyWhenAnnounced() {
        func route(_ target: String, announced: [String] = ["blog.test:5173"]) -> LANProxy.Route? {
            LANProxy.Request(head: Array("CONNECT \(target) HTTP/1.1\r\n\r\n".utf8)).map {
                LANProxy.route($0, configuration: configuration) { host, port in announced.contains("\(host):\(port)") }
            }
        }
        XCTAssertEqual(route("blog.test:5173"), .dial(5173))
        XCTAssertEqual(route("Blog.Test:5173"), .dial(5173))
        XCTAssertEqual(route("blog.test:5174"), refused)
        XCTAssertEqual(route("shop.test:5173"), refused)
        XCTAssertEqual(route("blog.test:5173", announced: []), refused)
        XCTAssertEqual(route("example.com:5173", announced: ["example.com:5173"]), refused, "never off the suffix")
        XCTAssertEqual(route("blog.test:8899", announced: ["blog.test:8899"]), refused, "never the listener itself")
        XCTAssertEqual(route("blog.test:443", announced: ["blog.test:443"]), .tunnel("/h/run/lan.sock"))
    }

    func testAPlainHttpRequestIsSentOnInOriginFormAsOneRequest() {
        let sent = route("POST http://Blog.test/a/b?c=d HTTP/1.1\r\nHost: blog.test\r\nProxy-Connection: keep-alive\r\n"
            + "Connection: keep-alive\r\nProxy-Authorization: Basic eA==\r\nContent-Length: 3")
        guard case .forward(let socket, let bytes) = sent else { return XCTFail(String(describing: sent)) }
        XCTAssertEqual(socket, "/h/run/lan-http.sock")
        XCTAssertEqual(String(decoding: bytes, as: UTF8.self),
                       "POST /a/b?c=d HTTP/1.1\r\nHost: blog.test\r\nContent-Length: 3\r\nConnection: close\r\n\r\n")
        guard case .forward(_, let root) = route("GET http://blog.test HTTP/1.1\r\nHost: blog.test") else {
            return XCTFail("no path")
        }
        XCTAssertTrue(String(decoding: root, as: UTF8.self).hasPrefix("GET / HTTP/1.1\r\n"))
    }

    func testOnlyTheSetupFilesAreServed() {
        XCTAssertEqual(route("GET / HTTP/1.1\r\nHost: 192.168.1.5:8899"), .file("index.html"))
        XCTAssertEqual(route("GET /?x=1 HTTP/1.1"), .file("index.html"))
        XCTAssertEqual(route("GET /proxy.pac HTTP/1.1"), .file("proxy.pac"))
        XCTAssertEqual(route("HEAD /paddock-ca.crt HTTP/1.1"), .file("paddock-ca.crt"))
        for path in ["/root.key", "/../state.json", "/..%2f..%2fstate.json", "/index.html/..", "//proxy.pac",
                     "/lan/proxy.pac", "/favicon.ico"] {
            XCTAssertEqual(route("GET \(path) HTTP/1.1"), .refused(status: "404 Not Found", text: "Not found.\n"), path)
        }
        XCTAssertEqual(route("POST / HTTP/1.1"), .refused(status: "405 Method Not Allowed", text: "Not allowed.\n"))
    }

    func testAMalformedHeadIsNotARequest() {
        XCTAssertNil(LANProxy.Request(head: Array("GET /\r\n\r\n".utf8)))
        XCTAssertNil(LANProxy.Request(head: Array("\r\n\r\n".utf8)))
        XCTAssertNil(LANProxy.Request(head: Array("GET / SPDY/3\r\n\r\n".utf8)))
    }

    /// Links back to the listener echo the device's own Host header only when it is a plain address.
    func testItsOwnAddressIsEchoedOnlyWhenPlain() {
        func own(_ host: String) -> String? {
            LANProxy.Request(head: Array("GET / HTTP/1.1\r\nHost: \(host)\r\n\r\n".utf8))?.ownAddress(fallbackPort: 8899)
        }
        XCTAssertEqual(own("192.168.1.5:8899"), "192.168.1.5:8899")
        XCTAssertEqual(own("My-Mac.local:8899"), "My-Mac.local:8899")
        XCTAssertEqual(own("x\"><script>alert(1)</script>"), "localhost:8899")
        XCTAssertEqual(own("a b"), "localhost:8899")
    }

    func testArgumentsRoundTripAndBadOnesAreRefused() {
        XCTAssertEqual(LANProxy.Configuration(arguments: configuration.arguments), configuration)
        XCTAssertNil(LANProxy.Configuration(arguments: []))
        var low = configuration.arguments
        low[0] = "80"
        XCTAssertNil(LANProxy.Configuration(arguments: low), "the listener never takes a privileged port")
        var long = configuration.arguments
        long[4] = "/" + String(repeating: "x", count: 200)
        XCTAssertNil(LANProxy.Configuration(arguments: long))
    }
}

final class LANFilesTests: XCTestCase {
    func testTheRulesSendOnlySharedSitesThroughPaddock() {
        let pac = LANFiles.pac(hosts: ["blog.test", "shop.test"])
        XCTAssertTrue(pac.contains("host === \"blog.test\" || dnsDomainIs(host, \".blog.test\")"), pac)
        XCTAssertTrue(pac.contains("dnsDomainIs(host, \".shop.test\")"), pac)
        XCTAssertTrue(pac.contains("return \"PROXY \(LANProxy.selfToken)\";"), pac)
        XCTAssertTrue(pac.hasSuffix("  return \"DIRECT\";\n}\n"), pac)
        // What a shared site's pages load from goes through Paddock too, without being listed as a site to open.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("paddock-lanfiles-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try? LANFiles.write(hosts: ["blog.test"], rootCertificate: nil, to: folder, alsoProxied: ["storage.paddock.test"])
        let rules = (try? String(contentsOf: folder.appendingPathComponent(LANFiles.rules), encoding: .utf8)) ?? ""
        XCTAssertTrue(rules.contains("host === \"storage.paddock.test\""))
        let listed = (try? String(contentsOf: folder.appendingPathComponent(LANFiles.setupPage), encoding: .utf8)) ?? ""
        XCTAssertTrue(listed.contains("https://blog.test/"))
        XCTAssertFalse(listed.contains("storage.paddock.test"))
        let none = LANFiles.pac(hosts: [])
        XCTAssertFalse(none.contains("PROXY"), "with nothing shared a device proxies nothing")
        XCTAssertFalse(LANFiles.pac(hosts: ["a\"; return \"PROXY evil"]).contains("evil"))
    }

    func testTheFolderHoldsThePageTheRulesAndThePublicCertificateOnly() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lanfiles-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let root = folder.appendingPathComponent("src-root.crt")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("-----BEGIN CERTIFICATE-----\nabc\n-----END CERTIFICATE-----\n".utf8).write(to: root)
        let out = folder.appendingPathComponent("lan")
        try LANFiles.write(hosts: ["shop.test", "blog.test"], rootCertificate: root, to: out)
        XCTAssertEqual(Set(try FileManager.default.contentsOfDirectory(atPath: out.path)),
                       LANFiles.served.union([LANDevServers.fileName]))
        XCTAssertFalse(LANFiles.served.contains(LANDevServers.fileName), "the listener's own list is never served")
        let page = try String(contentsOf: out.appendingPathComponent("index.html"), encoding: .utf8)
        XCTAssertTrue(page.contains("https://blog.test/"))
        XCTAssertTrue(page.contains("Install Paddock's certificate"))
        XCTAssertTrue(page.contains("http://\(LANProxy.selfToken)/proxy.pac"))

        try LANFiles.write(hosts: [], rootCertificate: nil, to: out)
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.appendingPathComponent("paddock-ca.crt").path))
        let empty = try String(contentsOf: out.appendingPathComponent("index.html"), encoding: .utf8)
        XCTAssertTrue(empty.contains("No sites are shared yet"))
        XCTAssertFalse(empty.contains("Install Paddock's certificate"))
    }
}

final class LANDevServersTests: XCTestCase {
    private let servers = LANDevServers(sites: ["blog.test": "/s/blog"], reserved: [5432, 8899])

    private func allows(_ host: String, _ port: Int, hot: String?, listeners: [String] = ["/s/blog"]) -> Bool {
        servers.allows(host: host, port: port, readHot: { folder in
            XCTAssertEqual(folder, "/s/blog")
            return hot
        }, listenerFolders: { _ in listeners })
    }

    func testOnlyTheAnnouncedHostAndPortOfASharedSiteIsAllowed() {
        XCTAssertTrue(allows("blog.test", 5173, hot: "https://blog.test:5173"))
        XCTAssertTrue(allows("BLOG.test", 5173, hot: "https://blog.test:5173\n"))
        XCTAssertTrue(allows("blog.test", 5173, hot: "https://blog.test:5173/base"))
        XCTAssertTrue(allows("vite.blog.test", 5173, hot: "https://vite.blog.test:5173"))
        XCTAssertFalse(allows("blog.test", 5174, hot: "https://blog.test:5173"), "another port")
        XCTAssertFalse(allows("api.blog.test", 5173, hot: "https://blog.test:5173"), "another name")
        XCTAssertFalse(allows("blog.test", 5173, hot: nil), "no dev server running")
        XCTAssertFalse(allows("blog.test", 5173, hot: "http://[::1]:5173"), "a loopback dev server is this Mac's only")
        XCTAssertFalse(allows("blog.test", 5173, hot: "http://localhost:5173"))
        XCTAssertFalse(allows("blog.test", 443, hot: "https://blog.test"), "no explicit port")
        XCTAssertFalse(allows("blog.test", 5173, hot: "https://blog.test:5173 https://x.test:1"))
        XCTAssertFalse(allows("blog.test", 5173, hot: "https://user@blog.test:5173"))
        XCTAssertFalse(servers.allows(host: "shop.test", port: 5173, readHot: { _ in "https://shop.test:5173" },
                                      listenerFolders: { _ in ["/s/shop"] }), "not shared")
        XCTAssertFalse(servers.allows(host: "evilblog.test", port: 5173, readHot: { _ in "https://evilblog.test:5173" },
                                      listenerFolders: { _ in ["/s/blog"] }))
    }

    /// The hot file is only a claim. The program on the port has to have been started in the site's folder.
    func testTheListenerMustBelongToTheSite() {
        let hot = "https://blog.test:5173"
        XCTAssertTrue(allows("blog.test", 5173, hot: hot, listeners: ["/s/blog"]))
        XCTAssertTrue(allows("blog.test", 5173, hot: hot, listeners: ["/s/blog/frontend"]), "a subfolder of the site")
        XCTAssertFalse(allows("blog.test", 5173, hot: hot, listeners: []), "a stale hot file: nothing listens")
        XCTAssertFalse(allows("blog.test", 5173, hot: hot, listeners: ["/s/shop"]), "another project took the port")
        XCTAssertFalse(allows("blog.test", 5173, hot: hot, listeners: ["/s/blog-old"]), "a folder that only starts the same")
        XCTAssertFalse(allows("blog.test", 5173, hot: hot, listeners: ["/s/blog", "/usr/local/var/mysql"]),
                       "every listener on the port, not just one")
    }

    func testAHotFileCannotOpenAServiceOrPrivilegedPort() {
        XCTAssertFalse(allows("blog.test", 5432, hot: "https://blog.test:5432"), "a database stays private")
        XCTAssertFalse(allows("blog.test", 8899, hot: "https://blog.test:8899"))
        XCTAssertFalse(allows("blog.test", 22, hot: "https://blog.test:22"))
        XCTAssertFalse(allows("blog.test", 80, hot: "http://blog.test:80"))
    }

    func testTheListRoundTripsAsText() {
        XCTAssertEqual(LANDevServers(text: servers.text), servers)
        XCTAssertEqual(LANDevServers(text: "junk\nsite\tonly-two\n"), LANDevServers())
    }
}

final class DevServerCertificatesTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("devcerts-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root)
    }

    private let issued = URL(fileURLWithPath: "/h/caddy/certificates/local")
    private var folder: URL { root.appendingPathComponent("valet") }
    private var certificates: URL { folder.appendingPathComponent("Certificates") }
    private let fm = FileManager.default

    func testTheFolderIsWhatLaravelsVitePluginLooksFor() throws {
        XCTAssertTrue(try DevServerCertificates.sync(hosts: ["blog.test", "shop.test"], tld: "test", issued: issued, folder: folder))
        let config = try JSONSerialization.jsonObject(with: Data(contentsOf: folder.appendingPathComponent("config.json")))
        XCTAssertEqual((config as? [String: String])?["tld"], "test")
        XCTAssertEqual(try fm.destinationOfSymbolicLink(atPath: certificates.appendingPathComponent("blog.test.crt").path),
                       "/h/caddy/certificates/local/blog.test/blog.test.crt")
        XCTAssertEqual(try fm.destinationOfSymbolicLink(atPath: certificates.appendingPathComponent("blog.test.key").path),
                       "/h/caddy/certificates/local/blog.test/blog.test.key")

        XCTAssertTrue(try DevServerCertificates.sync(hosts: ["shop.test"], tld: "test", issued: issued, folder: folder))
        XCTAssertEqual(Set(try fm.contentsOfDirectory(atPath: certificates.path)), ["shop.test.crt", "shop.test.key"])

        XCTAssertTrue(try DevServerCertificates.sync(hosts: [], tld: "test", issued: issued, folder: folder))
        XCTAssertFalse(fm.fileExists(atPath: folder.path), "nothing shared, nothing left behind")
    }

    func testAFolderPaddockDidNotMakeIsLeftAlone() throws {
        try fm.createDirectory(at: certificates, withIntermediateDirectories: true)
        try Data("{\"tld\":\"dev\"}".utf8).write(to: folder.appendingPathComponent("config.json"))
        XCTAssertFalse(try DevServerCertificates.sync(hosts: ["blog.test"], tld: "test", issued: issued, folder: folder))
        XCTAssertFalse(try DevServerCertificates.sync(hosts: [], tld: "test", issued: issued, folder: folder))
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("config.json"), encoding: .utf8), "{\"tld\":\"dev\"}")
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: certificates.path), [])
    }

    /// Only what Paddock made is ever removed: its links, its marker, its own config, an empty folder.
    func testFilesSomeoneElseAddedSurviveEverySync() throws {
        XCTAssertTrue(try DevServerCertificates.sync(hosts: ["blog.test"], tld: "test", issued: issued, folder: folder))
        let foreignKey = certificates.appendingPathComponent("other.test.key")
        try Data("their key".utf8).write(to: foreignKey)
        let foreignLink = certificates.appendingPathComponent("elsewhere.crt")
        try fm.createSymbolicLink(atPath: foreignLink.path, withDestinationPath: "/somewhere/else.crt")
        let note = folder.appendingPathComponent("notes.txt")
        try Data("mine".utf8).write(to: note)

        XCTAssertTrue(try DevServerCertificates.sync(hosts: ["shop.test"], tld: "test", issued: issued, folder: folder))
        XCTAssertEqual(Set(try fm.contentsOfDirectory(atPath: certificates.path)),
                       ["shop.test.crt", "shop.test.key", "other.test.key", "elsewhere.crt"])

        XCTAssertTrue(try DevServerCertificates.sync(hosts: [], tld: "test", issued: issued, folder: folder))
        XCTAssertEqual(try String(contentsOf: foreignKey, encoding: .utf8), "their key")
        XCTAssertEqual(try fm.destinationOfSymbolicLink(atPath: foreignLink.path), "/somewhere/else.crt")
        XCTAssertEqual(try String(contentsOf: note, encoding: .utf8), "mine")
        XCTAssertFalse(fm.fileExists(atPath: folder.appendingPathComponent(".paddock").path))
        XCTAssertFalse(fm.fileExists(atPath: folder.appendingPathComponent("config.json").path))
    }

    /// Valet installed into a folder Paddock had marked: its config has more than a suffix, so Paddock stops.
    func testAConfigThatIsNoLongerPaddocksStopsEverything() throws {
        XCTAssertTrue(try DevServerCertificates.sync(hosts: ["blog.test"], tld: "test", issued: issued, folder: folder))
        let valet = "{\"tld\":\"test\",\"paths\":[\"/Users/x/Sites\"],\"loopback\":\"127.0.0.1\"}"
        try Data(valet.utf8).write(to: folder.appendingPathComponent("config.json"))
        XCTAssertFalse(try DevServerCertificates.sync(hosts: ["shop.test"], tld: "test", issued: issued, folder: folder))
        XCTAssertFalse(try DevServerCertificates.sync(hosts: [], tld: "test", issued: issued, folder: folder))
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("config.json"), encoding: .utf8), valet)
        XCTAssertEqual(Set(try fm.contentsOfDirectory(atPath: certificates.path)), ["blog.test.crt", "blog.test.key"])
    }

    /// A Certificates entry that is a link must never lead a delete outside the folder.
    func testALinkedCertificatesFolderIsNeverFollowed() throws {
        XCTAssertTrue(try DevServerCertificates.sync(hosts: ["blog.test"], tld: "test", issued: issued, folder: folder))
        let outside = root.appendingPathComponent("outside")
        try fm.createDirectory(at: outside, withIntermediateDirectories: true)
        let victim = outside.appendingPathComponent("blog.test.crt")
        try fm.createSymbolicLink(atPath: victim.path, withDestinationPath: "/h/caddy/certificates/local/blog.test/blog.test.crt")
        try fm.removeItem(at: certificates)
        try fm.createSymbolicLink(at: certificates, withDestinationURL: outside)
        XCTAssertFalse(try DevServerCertificates.sync(hosts: [], tld: "test", issued: issued, folder: folder))
        XCTAssertFalse(try DevServerCertificates.sync(hosts: ["shop.test"], tld: "test", issued: issued, folder: folder))
        XCTAssertNotNil(try? fm.destinationOfSymbolicLink(atPath: victim.path), "nothing outside the folder was touched")
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: outside.path), ["blog.test.crt"])
    }

    func testOnlyTheRealHomeUsesTheFolderInTheOwnersHomeDirectory() {
        let scratch = Paths(home: URL(fileURLWithPath: "/tmp/pdk/home", isDirectory: true))
        XCTAssertEqual(DevServerCertificates.folder(paths: scratch).path, "/tmp/pdk/home/valet-compat")
        XCTAssertTrue(DevServerCertificates.folder(paths: .system).path.hasSuffix("/.config/valet"))
    }
}
