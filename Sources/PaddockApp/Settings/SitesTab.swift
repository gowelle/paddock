import AppKit
import PaddockCore
import SwiftUI

/// How a view inside the main window asks it to show another area. Nil outside the main window (the old
/// Settings window), where the same view opens the matching window.
private struct OpenAreaKey: EnvironmentKey {
    static let defaultValue: ((MainArea) -> Void)? = nil
}

extension EnvironmentValues {
    var openArea: ((MainArea) -> Void)? {
        get { self[OpenAreaKey.self] }
        set { self[OpenAreaKey.self] = newValue }
    }
}

/// Every site: its state, whether it is secured, its PHP version, and what can be done with it. One
/// visible action a row (Check), and the rest in the row's menu. Sharing lives in Devices; a shared
/// site only says so here.
struct SitesTab: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var doctor = AppDelegate.doctor
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openArea) private var openArea

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("Sites").font(Theme.heading(22))
                Text(summary).foregroundStyle(Theme.inkMuted).lineLimit(1).truncationMode(.middle)
                Spacer()
                if let folder = model.sitesFolder {
                    Button("Open Sites Folder") { NSWorkspace.shared.open(folder) }
                }
            }

            Table(model.sites) {
                TableColumn("Site") { site in siteCell(site) }
                TableColumn("Secure") { site in
                    Toggle("", isOn: Binding(
                        get: { site.secured },
                        set: { on in
                            Task { await model.perform(on ? .secure(site: site.name) : .unsecure(site: site.name)) }
                        }))
                        .labelsHidden()
                        .toggleStyle(.checkbox)
                        .tint(Theme.ok)
                        .disabled(model.isBusy(.secure(site: site.name)) || model.isBusy(.unsecure(site: site.name)))
                        .help(site.secured ? "Served over HTTPS" : "Serve \(site.host) over HTTPS")
                        .accessibilityLabel(Text("Serve \(site.host) over HTTPS"))
                }
                .width(60)
                TableColumn("PHP") { site in phpPicker(site) }
                    .width(150)
                TableColumn("") { site in actions(site) }
                    .width(118)
            }
            .tableSurface()

            if model.sites.isEmpty {
                TableCaption("No sites yet. Put a project folder in your sites folder and it appears here.")
            }
            if let notice = model.trustNotice {
                TableCaption(notice)
            }
            SettingsFooter().padding(.horizontal, -20).padding(.bottom, -12)
        }
        .padding(20)
    }

    /// `3 sites in ~/Paddock`, or what there is to say when there are none.
    private var summary: String {
        let count = model.sites.count
        let sites = "\(count) site\(count == 1 ? "" : "s")"
        guard let folder = model.sitesFolder else { return sites }
        return "\(sites) · \((folder.path as NSString).abbreviatingWithTildeInPath)"
    }

    private var sharingOn: Bool { model.status?.lan?.enabled == true }

    /// The dot, the address as a link that opens it, and a quiet tag when a device can open it too.
    private func siteCell(_ site: Site) -> some View {
        HStack(spacing: 8) {
            StatusDot(state: dotState(site)).frame(width: 14, height: 14)
            Link(site.host, destination: URL(string: site.url) ?? URL(fileURLWithPath: site.path))
                .foregroundStyle(Theme.accentText)
                .lineLimit(1)
                .help("Open \(site.url)")
            if let problem = problem(site) {
                Text(problem).foregroundStyle(Theme.badText).lineLimit(1)
            }
            if site.lan && sharingOn {
                Button { openArea?(.devices) } label: {
                    Text("Shared")
                        .font(.caption)
                        .foregroundStyle(Theme.inkMuted)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 1.5)
                        .overlay(Capsule().stroke(Theme.lineStrong))
                }
                .buttonStyle(.plain)
                .disabled(openArea == nil)
                .help("Devices on this network can open \(site.host). Manage sharing in Devices.")
            }
        }
    }

    private func dotState(_ site: Site) -> StatusDot.State {
        if problem(site) != nil { return .blocked }
        return model.isServing ? .running : .stopped
    }

    /// What is wrong with the site, as the Overview says it: `queue crashed`.
    private func problem(_ site: Site) -> String? {
        model.overviewSites.first { $0.title == site.host && $0.state == .broken }?.detail
    }

    /// Check, the one thing done often enough to show, and a menu for the rest.
    private func actions(_ site: Site) -> some View {
        HStack(spacing: 6) {
            // Bordered by name: inside a table cell a plain button draws as bare text.
            Button("Check") { check(site) }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Walk the path to \(site.host) and say what is wrong")
            Menu {
                Button("Open in Browser") {
                    if let url = URL(string: site.url) { NSWorkspace.shared.open(url) }
                }
                Button("Copy Address") { model.copyLANLink(site.url) }
                Button("Show in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: site.path)])
                }
                Divider()
                Toggle("Share on This Network", isOn: Binding(
                    get: { site.lan },
                    set: { on in Task { await model.perform(.lanSite(site: site.name, enabled: on)) } }))
                if openArea != nil {
                    Button("Device Setup…") { openArea?(.devices) }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("More for \(site.host)")
            .accessibilityLabel(Text("More for \(site.host)"))
        }
    }

    /// In the main window Doctor is an area; elsewhere it is its own window.
    private func check(_ site: Site) {
        doctor.target = site.name
        if let openArea {
            openArea(.doctor)
        } else {
            openWindow(id: DoctorView.windowID)
        }
        Task { await doctor.check() }
    }

    /// `Default (<v>)` follows the default PHP; a version pins the site to it.
    private func phpPicker(_ site: Site) -> some View {
        Picker("", selection: Binding<PHPVersion?>(
            get: { site.pinned ? site.php : nil },
            set: { version in
                Task {
                    await model.perform(version.map { .isolate(site: site.name, version: $0) }
                                        ?? .unisolate(site: site.name))
                }
            })) {
            Text(model.defaultPHPLabel).tag(PHPVersion?.none)
            ForEach(model.installedPHP, id: \.self) { version in
                Text("PHP \(version.description)").tag(Optional(version))
            }
        }
        .labelsHidden()
        .accessibilityLabel(Text("PHP version for \(site.host)"))
    }
}
