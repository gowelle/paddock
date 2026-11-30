import XCTest
@testable import PaddockCore

final class PHPCertificatesTests: XCTestCase {
    private var root: URL!
    private var paths: Paths!
    private var system: URL!
    private var authority: URL!
    private let v85 = PHPVersion("8.5")!
    private let certificate = "-----BEGIN CERTIFICATE-----\nMIIB\n-----END CERTIFICATE-----\n"

    override func setUpWithError() throws {
        root = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("pdk phpca-\(UUID().uuidString)", isDirectory: true)
        paths = Paths(home: root.appendingPathComponent("home", isDirectory: true))
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        system = root.appendingPathComponent("cert.pem")
        authority = root.appendingPathComponent("root.crt")
        try Data("system authorities".utf8).write(to: system)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root)
    }

    private func list() -> String? { try? String(contentsOf: paths.phpCertificates, encoding: .utf8) }

    /// macOS's own authorities first (so the rest of the internet is still trusted), then Paddock's root.
    func testTheListHoldsTheSystemsAuthoritiesAndPaddocksRoot() throws {
        try Data(certificate.utf8).write(to: authority)
        XCTAssertTrue(try PHPCertificates.write(root: authority, to: paths.phpCertificates, system: system))
        XCTAssertEqual(list(), "system authorities\n\nPaddock Local Authority\n" + certificate)
    }

    /// Before the first secured site there is no root: PHP still gets the system's list, at the same path,
    /// so the root is trusted the moment it is written, with no restart.
    func testWithoutARootTheListIsTheSystemsAndTheRootIsAddedLater() throws {
        XCTAssertTrue(try PHPCertificates.write(root: nil, to: paths.phpCertificates, system: system))
        XCTAssertEqual(list(), "system authorities\n")
        XCTAssertFalse(try PHPCertificates.write(root: authority, to: paths.phpCertificates, system: system),
                       "a root named but not on disk yet changes nothing")
        try Data(certificate.utf8).write(to: authority)
        XCTAssertTrue(try PHPCertificates.write(root: authority, to: paths.phpCertificates, system: system))
        XCTAssertTrue(list()?.hasSuffix(certificate) == true)
    }

    func testAnUnchangedListIsNotRewritten() throws {
        try Data(certificate.utf8).write(to: authority)
        XCTAssertTrue(try PHPCertificates.write(root: authority, to: paths.phpCertificates, system: system))
        XCTAssertFalse(try PHPCertificates.write(root: authority, to: paths.phpCertificates, system: system))
    }

    /// A file that is not a certificate is never put in front of PHP as one.
    func testSomethingThatIsNotACertificateIsLeftOut() throws {
        try Data("<html>".utf8).write(to: authority)
        try PHPCertificates.write(root: authority, to: paths.phpCertificates, system: system)
        XCTAssertEqual(list(), "system authorities\n")
    }

    /// Nothing to check against: PHP keeps its own default instead of an empty list that refuses everything.
    func testWithNeitherThereIsNoListAndNoArguments() throws {
        let missing = root.appendingPathComponent("none.pem")
        XCTAssertFalse(try PHPCertificates.write(root: nil, to: paths.phpCertificates, system: missing))
        XCTAssertNil(list())
        XCTAssertEqual(PHPCertificates.arguments(paths: paths), [])
    }

    func testPHPIsPointedAtTheListForItsStreamsAndForCurl() throws {
        try PHPCertificates.write(root: nil, to: paths.phpCertificates, system: system)
        let file = paths.phpCertificates.path
        XCTAssertEqual(PHPCertificates.arguments(paths: paths),
                       ["-d", "openssl.cafile=\(file)", "-d", "curl.cainfo=\(file)"])
    }

    /// A command-line setting beats php.ini, so what the user chose there themselves is not overridden.
    func testASettingTheUsersIniMakesIsLeftToThem() throws {
        try PHPCertificates.write(root: nil, to: paths.phpCertificates, system: system)
        let ini = root.appendingPathComponent("php.ini")
        try Data("; openssl.cafile = /commented\ncurl.cainfo = /their/own.pem\n".utf8).write(to: ini)
        XCTAssertEqual(PHPCertificates.arguments(paths: paths, ini: ini),
                       ["-d", "openssl.cafile=\(paths.phpCertificates.path)"])
    }
}
