import Foundation

/// Lets PHP open this Mac's own secured sites. PHP checks a server's certificate against a list of
/// authorities in a file, not against the keychain, so it refuses `https://shop.test` (and object storage's
/// HTTPS name) even though the browser trusts them. Paddock keeps one file holding macOS's own list and its
/// root, and starts PHP pointing at it. Like Xdebug this is done from PHP's command line, so the user's
/// php.ini is never edited, and a setting they made there themselves is left alone.
public enum PHPCertificates {
    /// The list of authorities macOS ships for command-line programs, and PHP's default.
    public static let systemList = URL(fileURLWithPath: "/etc/ssl/cert.pem")

    /// The two settings PHP reads the list from: its own streams (`file_get_contents`, mail, sockets) and curl
    /// (Laravel's HTTP client, Guzzle, every cloud storage library).
    static let settings = ["openssl.cafile", "curl.cainfo"]

    /// Writes the list: `system`'s authorities, then Paddock's `root` when there is one. Rewritten only when
    /// its contents change, and in one step, so a PHP request reading it never sees half a file.
    /// PHP reads it for each connection, so a root made later (the first secured site) is trusted without a
    /// restart. Returns whether the file was written.
    @discardableResult
    public static func write(root: URL?, to file: URL, system: URL = systemList) throws -> Bool {
        var text = (try? String(contentsOf: system, encoding: .utf8)) ?? ""
        if !text.isEmpty, !text.hasSuffix("\n") { text += "\n" }
        if let root, let certificate = try? String(contentsOf: root, encoding: .utf8),
           certificate.contains("-----BEGIN CERTIFICATE-----") {
            text += "\n\(Caddyfile.authorityName)\n" + certificate
            if !text.hasSuffix("\n") { text += "\n" }
        }
        // With neither there is nothing PHP could check against; its own default is better than an empty list.
        guard !text.isEmpty else {
            try? FileManager.default.removeItem(at: file)
            return false
        }
        if let current = try? String(contentsOf: file, encoding: .utf8), current == text { return false }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file, options: .atomic)
        return true
    }

    /// What PHP is started with to use the list, once it exists; a setting the user's php.ini (`ini`) makes
    /// itself is left out, since a command-line setting would override theirs.
    public static func arguments(paths: Paths, ini: URL? = nil) -> [String] {
        guard FileManager.default.fileExists(atPath: paths.phpCertificates.path) else { return [] }
        let theirs = ini.flatMap { try? String(contentsOf: $0, encoding: .utf8) }.map(Xdebug.settings(in:)) ?? []
        return settings.filter { !theirs.contains($0) }.flatMap { ["-d", "\($0)=\(paths.phpCertificates.path)"] }
    }
}
