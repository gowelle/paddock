import Foundation
import Network
import PaddockCore
import UserNotifications

/// Shows a notification when this Mac's LAN address changes, naming the old address and the new one, so a phone
/// or another computer that stops reaching the Mac is not a mystery. `LANAddressWatch` decides what is news.
///
/// Reads the address after the network settles from a change (`NWPathMonitor`), and once a minute besides: a
/// router can hand out a new address on the same Wi-Fi without the path changing.
@MainActor
final class LANAddressNotifier {
    /// One notice at a time: a newer change replaces the one still on screen.
    static let identifier = "paddock.lan-address"
    /// Seconds after the last path change before the address is read: an interface comes up before it has an
    /// address, and a move between networks passes through several paths in a second or two.
    static let settleDelay: TimeInterval = 3
    /// Seconds between reads without a path change.
    static let pollInterval: TimeInterval = 60

    /// Any change to the address, announced or not (going offline too): the app refreshes its status, so the
    /// Devices area and the setup link show the address the Mac has now.
    var changed: (@MainActor () -> Void)?

    private var watch = LANAddressWatch()
    private let monitor = NWPathMonitor()
    private var settling: Task<Void, Never>?
    private var polling: Task<Void, Never>?
    /// Only when running as the bundle: a plain executable (`swift run`) has no notification centre.
    private var isAvailable: Bool { Bundle.main.bundleIdentifier != nil }
    private lazy var center = UNUserNotificationCenter.current()

    /// Remembers the address the Mac has now (not news) and starts watching. Permission to notify is asked for
    /// by `CrashNotifier.start()`, which runs first. Safe to call twice: the second call does nothing.
    func start() {
        guard polling == nil else { return }
        _ = watch.observe(LANAddress.primaryIPv4())
        monitor.pathUpdateHandler = { [weak self] _ in
            Task { @MainActor in self?.checkWhenSettled() }
        }
        monitor.start(queue: DispatchQueue(label: "paddock.lan-address"))
        polling = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(Self.pollInterval * 1_000_000_000))
                self?.check()
            }
        }
    }

    /// Each path change restarts the wait, so a burst of them ends in one read.
    private func checkWhenSettled() {
        settling?.cancel()
        settling = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.settleDelay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.check()
        }
    }

    /// Reads on the main actor, so two reads are never taken in one order and judged in another. `getifaddrs`
    /// lists the interfaces in memory and does not wait on the network.
    private func check() {
        let before = watch.current
        let change = watch.observe(LANAddress.primaryIPv4())
        if watch.current != before { changed?() }
        if let change { announce(change) }
    }

    private func announce(_ change: LANAddressChange) {
        guard isAvailable else { return }
        let content = UNMutableNotificationContent()
        content.title = Messages.lanAddressChangedTitle
        content.body = Messages.lanAddressChanged(change)
        content.userInfo = ["id": Self.identifier]
        center.add(UNNotificationRequest(identifier: Self.identifier, content: content, trigger: nil))
    }
}
