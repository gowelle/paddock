import Foundation
import XCTest
import PaddockTestSupport
@testable import PaddockCore

/// The LAN listener is a proxy through which another device opens the chosen sites at their own addresses,
/// and nothing else.
final class LANEngineTests: XCTestCase {
    private var home: TestHome!
    private var engine: Engine?

    override func setUpWithError() throws {
        try TestSupport.requireVendored()
        home = try TestHome()
    }

    override func tearDown() {
        engine?.shutdown()
        engine = nil
        home?.cleanUp()
    }

    private func freePort() -> Int {
        TestSupport.freeTCPPort(excluding: [home.settings.httpPort, home.settings.httpsPort, home.settings.dnsPort])
    }

    func testASharedSiteOpensAtItsOwnAddressThroughTheProxyAndNothingElseDoes() throws {
        let port = freePort()
        try StateStore(paths: home.paths).update { state in
            state.lanEnabled = true
            state.lanSites = ["plain-php"]
            state.secured = ["plain-php", "laravel-like"]
            state.lanPort = port
        }
        let engine = Engine.development(paths: home.paths, settings: home.settings,
                                        lanPortChooser: { _ in port })
        self.engine = engine
        try engine.start()
        XCTAssertTrue(engine.status().running, "blocked by \(String(describing: engine.status().blockedBy))")
        XCTAssertEqual(engine.status().lan?.running, true)
        let https = home.settings.httpsPort
        let http = home.settings.httpPort

        // The site, over HTTPS, under its own name and certificate.
        let root = home.paths.caddyData.appendingPathComponent("pki/authorities/local/root.crt").path
        let shared = try curl(["--cacert", root, "https://plain-php.test:\(https)/"], proxy: port)
        XCTAssertEqual(shared.status, 200, shared.body)
        XCTAssertTrue(shared.body.hasPrefix("plain:8.5"), shared.body)
        let subdomain = try curl(["--cacert", root, "https://www.plain-php.test:\(https)/"], proxy: port)
        XCTAssertEqual(subdomain.status, 200, subdomain.body)

        // Plain HTTP is answered as on this Mac: a secured site redirects to HTTPS.
        let plain = try curl(["http://plain-php.test:\(http)/a?b=1"], proxy: port)
        XCTAssertEqual(plain.status, 302, plain.body)

        // A site nobody shared is refused, though Caddy holds its certificate too.
        let unshared = try curl(["-k", "https://laravel-like.test:\(https)/"], proxy: port)
        XCTAssertEqual(unshared.status, 404, unshared.body)
        XCTAssertEqual(unshared.body, Messages.lanNotShared)
        XCTAssertFalse(unshared.body.contains("laravel:"), "only chosen sites are shared")
        let unsharedPlain = try curl(["http://laravel-like.test:\(http)/"], proxy: port)
        XCTAssertEqual(unsharedPlain.status, 404, unsharedPlain.body)
        XCTAssertFalse(unsharedPlain.body.contains("laravel:"), unsharedPlain.body)

        // Not an open proxy: other hosts, other ports and this Mac's own services are refused outright.
        for target in ["https://example.com/", "http://example.com/", "http://127.0.0.1:\(http)/",
                       "https://plain-php.test:\(freePort())/", "http://localhost:\(http)/"] {
            let refused = try curl(["-k", target], proxy: port)
            XCTAssertTrue(refused.status == 403 || refused.status == 0, "\(target): \(refused.status) \(refused.body)")
            XCTAssertFalse(refused.body.contains("plain:"), target)
        }
    }

    /// A shared site's wildcard must not let a device into another site whose folder is named under it.
    func testAFolderNamedUnderASharedSiteIsNotServedThroughItsWildcard() throws {
        try home.copyFixture("laravel-like", as: "admin.plain-php")
        let port = freePort()
        try StateStore(paths: home.paths).update { state in
            state.lanEnabled = true
            state.lanSites = ["plain-php"]
            state.secured = ["plain-php"]
            state.lanPort = port
        }
        let engine = Engine.development(paths: home.paths, settings: home.settings,
                                        lanPortChooser: { _ in port })
        self.engine = engine
        try engine.start()
        let https = home.settings.httpsPort
        let root = home.paths.caddyData.appendingPathComponent("pki/authorities/local/root.crt").path

        let shared = try curl(["--cacert", root, "https://plain-php.test:\(https)/"], proxy: port)
        XCTAssertTrue(shared.body.hasPrefix("plain:8.5"), shared.body)
        // An ordinary subdomain of the shared site is still that site.
        let subdomain = try curl(["--cacert", root, "https://www.plain-php.test:\(https)/"], proxy: port)
        XCTAssertTrue(subdomain.body.hasPrefix("plain:8.5"), subdomain.body)

        // admin.plain-php.test matches the shared site's wildcard and names another folder: refused.
        let other = try curl(["-k", "https://admin.plain-php.test:\(https)/"], proxy: port)
        XCTAssertEqual(other.status, 404, other.body)
        XCTAssertFalse(other.body.contains("laravel:"), other.body)
        // The same by a mismatched Host header inside a tunnel opened for the shared name.
        let smuggled = try curl(["-k", "-H", "Host: admin.plain-php.test:\(https)",
                                 "https://plain-php.test:\(https)/"], proxy: port)
        XCTAssertFalse(smuggled.body.contains("laravel:"), smuggled.body)

        // On this Mac nothing changed: the folder still answers under that name.
        let local = try curl(["-k", "--resolve", "admin.plain-php.test:\(https):127.0.0.1",
                              "https://admin.plain-php.test:\(https)/"])
        XCTAssertTrue(local.body.contains("laravel:"), local.body)
    }

    /// A shared site's dev server opens for a device exactly where the site's hot file says, and only there.
    func testASharedSitesDevServerIsReachedOnlyWhileItsHotFileAnnouncesIt() throws {
        let port = freePort()
        let devPort = TestSupport.freeTCPPort(excluding: [home.settings.httpPort, home.settings.httpsPort,
                                                          home.settings.dnsPort, port])
        try StateStore(paths: home.paths).update { state in
            state.lanEnabled = true
            state.lanSites = ["plain-php"]
            state.secured = ["plain-php"]
            state.lanPort = port
        }
        let engine = Engine.development(paths: home.paths, settings: home.settings,
                                        lanPortChooser: { _ in port })
        self.engine = engine
        try engine.start()

        // A stand-in dev server: plain HTTP on loopback (the listener copies bytes; what they are is the site's business).
        let server = Process()
        server.executableURL = Bundled.resources.appendingPathComponent("php/8.5/default/php")
        let docroot = try home.makeDirectory("dev")
        try Data("dev-server-says-hi".utf8).write(to: docroot.appendingPathComponent("hi.txt"))
        server.arguments = ["-S", "127.0.0.1:\(devPort)", "-t", docroot.path]
        // Started in the site's folder, as a dev server is: the listener checks that.
        server.currentDirectoryURL = home.parked.appendingPathComponent("plain-php", isDirectory: true)
        server.standardOutput = FileHandle.nullDevice
        server.standardError = FileHandle.nullDevice
        try server.run()
        defer { server.terminate() }
        XCTAssertTrue(waitFor { PortCheck.acceptsIPv4(port: devPort) }, "the stand-in dev server never listened")

        let target = "http://plain-php.test:\(devPort)/hi.txt"
        let before = try curl(["-p", target], proxy: port)
        XCTAssertNotEqual(before.body, "dev-server-says-hi", "no hot file, no way in")

        let publicFolder = home.parked.appendingPathComponent("plain-php/public", isDirectory: true)
        try FileManager.default.createDirectory(at: publicFolder, withIntermediateDirectories: true)
        let hot = publicFolder.appendingPathComponent("hot")
        try Data("http://plain-php.test:\(devPort)".utf8).write(to: hot)
        let during = try curl(["-p", target], proxy: port)
        XCTAssertEqual(during.status, 200, during.body)
        XCTAssertEqual(during.body, "dev-server-says-hi")

        let otherName = try curl(["-p", "http://laravel-like.test:\(devPort)/hi.txt"], proxy: port)
        XCTAssertNotEqual(otherName.body, "dev-server-says-hi", "only the site that announced it")

        try FileManager.default.removeItem(at: hot)
        let after = try curl(["-p", target], proxy: port)
        XCTAssertNotEqual(after.body, "dev-server-says-hi", "the dev server stopped: the way in closes")

        // A hot file that names a port some other program holds opens nothing: the claim is checked
        // against who is listening.
        let strangerPort = TestSupport.freeTCPPort(excluding: [home.settings.httpPort, home.settings.httpsPort,
                                                               home.settings.dnsPort, port, devPort])
        let stranger = Process()
        stranger.executableURL = Bundled.resources.appendingPathComponent("php/8.5/default/php")
        stranger.arguments = ["-S", "127.0.0.1:\(strangerPort)", "-t", docroot.path]
        stranger.currentDirectoryURL = docroot
        stranger.standardOutput = FileHandle.nullDevice
        stranger.standardError = FileHandle.nullDevice
        try stranger.run()
        defer { stranger.terminate() }
        XCTAssertTrue(waitFor { PortCheck.acceptsIPv4(port: strangerPort) })
        try Data("http://plain-php.test:\(strangerPort)".utf8).write(to: hot)
        let stolen = try curl(["-p", "http://plain-php.test:\(strangerPort)/hi.txt"], proxy: port)
        XCTAssertNotEqual(stolen.body, "dev-server-says-hi", "a program outside the site's folder is never reached")
        try FileManager.default.removeItem(at: hot)

        // The certificate folder Vite looks in follows what is shared, inside the scratch home.
        let folder = DevServerCertificates.folder(paths: home.paths)
        XCTAssertTrue(folder.path.hasPrefix(home.paths.home.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("config.json").path))
        XCTAssertNotNil(try? FileManager.default.destinationOfSymbolicLink(
            atPath: folder.appendingPathComponent("Certificates/plain-php.test.key").path))
    }

    func testTheSetupFilesNameTheSharedSitesAndFollowChanges() throws {
        let port = freePort()
        try StateStore(paths: home.paths).update { state in
            state.lanEnabled = true
            state.lanSites = ["plain-php"]
            state.secured = ["plain-php"]
            state.lanPort = port
        }
        let engine = Engine.development(paths: home.paths, settings: home.settings,
                                        lanPortChooser: { _ in port })
        self.engine = engine
        try engine.start()
        XCTAssertEqual(engine.status().lan?.address, "192.168.1.50")

        let page = try curl(["http://127.0.0.1:\(port)/"])
        XCTAssertEqual(page.status, 200, page.body)
        XCTAssertTrue(page.body.contains("https://plain-php.test/"), page.body)
        XCTAssertTrue(page.body.contains("http://127.0.0.1:\(port)/proxy.pac"), page.body)
        XCTAssertFalse(page.body.contains("laravel-like"), page.body)

        let rules = try curl(["http://127.0.0.1:\(port)/proxy.pac"])
        XCTAssertTrue(rules.body.contains("host === \"plain-php.test\""), rules.body)
        XCTAssertTrue(rules.body.contains("PROXY 127.0.0.1:\(port)"), rules.body)

        let certificate = try curl(["http://127.0.0.1:\(port)/paddock-ca.crt"])
        XCTAssertTrue(certificate.body.contains("BEGIN CERTIFICATE"), certificate.body)
        XCTAssertFalse(certificate.body.contains("PRIVATE KEY"), "only the public certificate is ever served")
        XCTAssertEqual(try curl(["http://127.0.0.1:\(port)/root.key"]).status, 404)

        try StateStore(paths: home.paths).update { $0.lanSites = ["laravel-like"] }
        try engine.reload()
        let after = try curl(["http://127.0.0.1:\(port)/proxy.pac"])
        XCTAssertTrue(after.body.contains("laravel-like.test"), after.body)
        XCTAssertFalse(after.body.contains("plain-php.test"), after.body)
    }

    func testALoadKeepsTheRunningLanPort() throws {
        let port = TestSupport.freeTCPPort(excluding: [home.settings.httpPort, home.settings.httpsPort,
                                                       home.settings.dnsPort])
        let other = TestSupport.freeTCPPort(excluding: [home.settings.httpPort, home.settings.httpsPort,
                                                        home.settings.dnsPort, port])
        try StateStore(paths: home.paths).update { state in
            state.lanEnabled = true
            state.lanSites = ["plain-php"]
            state.lanPort = port
        }
        let chooser = RecordingLANPortChooser(first: port, later: other)
        let engine = Engine.development(paths: home.paths, settings: home.settings,
                                        lanPortChooser: { chooser.choose(saved: $0) })
        self.engine = engine
        try engine.start()
        XCTAssertEqual(engine.status().lan?.port, port)

        try engine.reload()
        XCTAssertTrue(engine.status().lan?.running == true)
        XCTAssertEqual(engine.status().lan?.port, port, "a reload must not move a running listener")
        XCTAssertEqual(chooser.calls, 1)
    }

    func testKillingTheLanListenerLeavesPaddockServingAndStartRecovers() throws {
        let port = TestSupport.freeTCPPort(excluding: [home.settings.httpPort, home.settings.httpsPort,
                                                       home.settings.dnsPort])
        try StateStore(paths: home.paths).update { state in
            state.lanEnabled = true
            state.lanSites = ["plain-php"]
            state.lanPort = port
        }
        let engine = Engine.development(paths: home.paths, settings: home.settings,
                                        lanPortChooser: { _ in port })
        self.engine = engine
        try engine.start()

        let reported = try XCTUnwrap(engine.status().processes["lan"])
        let pid = try XCTUnwrap(Int32(reported.filter(\.isNumber)))
        XCTAssertEqual(kill(pid, SIGKILL), 0)

        XCTAssertTrue(waitFor { engine.status().lan?.running == false })
        XCTAssertTrue(engine.status().running, "the rest of Paddock keeps serving")

        try engine.start()
        XCTAssertTrue(engine.status().lan?.running == true)
        XCTAssertEqual(engine.status().lan?.port, port)
    }

    private func waitFor(_ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(3)
        while Date() < deadline {
            if condition() { return true }
            Thread.sleep(forTimeInterval: 0.02)
        }
        return condition()
    }

    private struct Response { let status: Int; let body: String }

    /// Returns `first` the first time, then `later`: shows whether a reload asks again.
    private final class RecordingLANPortChooser: @unchecked Sendable {
        private let lock = NSLock()
        private let first: Int
        private let later: Int
        private var count = 0

        init(first: Int, later: Int) {
            self.first = first
            self.later = later
        }

        func choose(saved: Int?) -> Int? {
            lock.lock()
            defer { lock.unlock() }
            count += 1
            return count == 1 ? first : later
        }

        var calls: Int {
            lock.lock()
            defer { lock.unlock() }
            return count
        }
    }
    /// curl, optionally through the LAN listener as its proxy. Status 0 means no HTTP answer came back.
    private func curl(_ arguments: [String], proxy: Int? = nil) throws -> Response {
        let curl = Process()
        curl.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
        curl.arguments = ["-q", "-s", "--max-time", "10", "-w", "\n%{http_code}"]
            + (proxy.map { ["-x", "http://127.0.0.1:\($0)"] } ?? ["--noproxy", "*"]) + arguments
        let out = Pipe()
        curl.standardOutput = out
        curl.standardError = FileHandle.nullDevice
        try curl.run()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        curl.waitUntilExit()
        var text = String(decoding: data, as: UTF8.self)
        let newline = try XCTUnwrap(text.lastIndex(of: "\n"), "curl output: \(text)")
        let status = Int(text[text.index(after: newline)...]) ?? -1
        text = String(text[..<newline])
        return Response(status: status, body: text)
    }
}
