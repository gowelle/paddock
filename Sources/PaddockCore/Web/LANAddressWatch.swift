import Foundation

/// This Mac's LAN address moved: a phone or another computer that reached it at `old` needs `new`.
public struct LANAddressChange: Equatable, Sendable {
    public let old: String
    public let new: String

    public init(old: String, new: String) {
        self.old = old
        self.new = new
    }
}

/// Decides when a new LAN address is news. Fed each address the app reads (`LANAddress.primaryIPv4()`), it
/// answers with a change to announce, or nil.
///
/// - The first address seen (at launch, or the first once the Mac comes online) is not news.
/// - The same address again is not news.
/// - Going offline (nil) is not news: the address is remembered, and coming back with the same one stays quiet.
/// - A different address than the last one known is news, even with an offline spell in between.
///
/// Kept in memory only: an address that changed while the app was not running is not announced.
public struct LANAddressWatch: Equatable, Sendable {
    /// The last address this Mac had, kept through offline spells; nil until one is seen.
    public private(set) var lastKnown: String?
    /// The address as last read: nil while this Mac has none.
    public private(set) var current: String?

    public init() {}

    public mutating func observe(_ address: String?) -> LANAddressChange? {
        current = address
        guard let address else { return nil }
        defer { lastKnown = address }
        guard let old = lastKnown, old != address else { return nil }
        return LANAddressChange(old: old, new: address)
    }
}
