import Foundation

/// What Paddock exposes to other devices on the same network: a separate listener (`LANProxy`) through
/// which they open the sites the owner picked, at the addresses this Mac uses for them. Nothing else
/// (services, Mailpit, databases) is reachable there.
public enum LAN {
    /// The port tried first; another in `fallbackPorts` is used when it is taken.
    /// Not 8080: Laravel Reverb and many dev servers take it. A device stores the port, so a saved one is kept.
    public static let defaultPort = 8899
    public static let fallbackPorts = 8899...8919
    /// Ports a normal user may bind, so a saved choice is one the LAN listener can use.
    public static func isUsablePort(_ port: Int) -> Bool { (1024...65535).contains(port) }

    /// The page a device opens to set itself up: `http://192.168.1.20:8899/`.
    public static func setupURL(address: String, port: Int) -> String { "http://\(address):\(port)/" }
}

/// The LAN listener as `status` reports it. Nil from a daemon that predates LAN exposure.
public struct LanStatus: Codable, Equatable, Sendable {
    /// The owner's master switch. Per-site choices mean nothing while it is off.
    public var enabled: Bool
    /// Whether the LAN listener has the port and forwards to Caddy now.
    public var running: Bool
    /// The port the listener holds (or would hold when started).
    public var port: Int
    /// This Mac's LAN address, for reaching the sites when mDNS names don't resolve; nil until known.
    public var address: String?

    public init(enabled: Bool, running: Bool, port: Int, address: String? = nil) {
        self.enabled = enabled
        self.running = running
        self.port = port
        self.address = address
    }

    private enum CodingKeys: String, CodingKey { case enabled, running, port, address }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        running = try c.decodeIfPresent(Bool.self, forKey: .running) ?? false
        port = (try? c.decodeIfPresent(Int.self, forKey: .port)) ?? nil ?? LAN.defaultPort
        address = try c.decodeIfPresent(String.self, forKey: .address)
    }
}
