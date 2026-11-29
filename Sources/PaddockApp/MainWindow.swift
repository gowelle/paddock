import AppKit
import PaddockCore
import SwiftUI

/// The areas of the main window, in the order the source list shows them.
enum MainArea: String, CaseIterable, Identifiable {
    case overview, sites, services, tasks
    case mail, logs, dumps, databases
    case devices, doctor
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Overview"
        case .sites: return "Sites"
        case .services: return "Services"
        case .tasks: return "Tasks"
        case .mail: return "Mail"
        case .logs: return "Logs"
        case .dumps: return "Dumps"
        case .databases: return "Databases"
        case .devices: return "Devices"
        case .doctor: return "Doctor"
        case .settings: return "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .overview: return "square.grid.2x2"
        case .sites: return "globe"
        case .services: return "shippingbox"
        case .tasks: return "terminal"
        case .mail: return "envelope"
        case .logs: return "doc.text"
        case .dumps: return "ladybug"
        case .databases: return "cylinder.split.1x2"
        case .devices: return "iphone"
        case .doctor: return "stethoscope"
        case .settings: return "gearshape"
        }
    }

    /// The source list's groups: what Paddock runs, the tools for looking inside it, and the rest.
    static let groups: [(title: String?, areas: [MainArea])] = [
        (nil, [.overview, .sites, .services, .tasks]),
        ("Tools", [.mail, .logs, .dumps, .databases]),
        ("Reach", [.devices, .doctor]),
        (nil, [.settings]),
    ]
}

/// Which area the main window shows, and the one way anything in the app asks for it: the menu, a
/// notification's button, a link in another area. There are no other windows to open.
@MainActor
final class MainRouter: ObservableObject {
    static let shared = MainRouter()

    @Published var area: MainArea

    init(area: MainArea = .overview) {
        self.area = area
    }

    /// Shows `area`, bringing the window forward (opening it when it is closed).
    func open(_ area: MainArea) {
        self.area = area
        NotificationCenter.default.post(name: MainWindowView.openRequest, object: nil)
    }
}

/// Paddock's one window: a source list of every area, and the chosen area beside it.
struct MainWindowView: View {
    static let windowID = "main"
    /// Fits a 13-inch Intel MacBook's screen with the Dock showing.
    static let size = CGSize(width: 1100, height: 660)
    /// Posted to ask for the window: the menu bar label, always alive, opens it.
    static let openRequest = Notification.Name("app.paddock.open-main-window")

    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var doctor: DoctorModel
    @ObservedObject private var router: MainRouter
    @EnvironmentObject private var dumps: DumpsModel
    @EnvironmentObject private var mail: MailModel
    /// How many dumps had arrived when Dumps was last in front.
    @SwiftUI.State private var seenDumps = 0

    /// The app's window follows the shared router; a snapshot names the area it wants.
    init(area: MainArea? = nil) {
        router = area.map { MainRouter(area: $0) } ?? .shared
    }

    private var area: MainArea { router.area }

    var body: some View {
        NavigationSplitView {
            List(selection: Binding(get: { area }, set: { router.area = $0 ?? .overview })) {
                ForEach(Array(MainArea.groups.enumerated()), id: \.offset) { _, group in
                    Section {
                        ForEach(group.areas) { item in
                            // No colour of Paddock's on a row: the system draws the label for every state of
                            // the row and the window (selected, focus elsewhere, inactive), and gets each right.
                            Label(item.title, systemImage: item.symbol)
                                .badge(badge(for: item))
                                .tag(item)
                        }
                    } header: {
                        if let title = group.title { Text(title) }
                    }
                }
            }
            // The system's own source list, material and all, for the same reason.
            .listStyle(.sidebar)
            // No wider than leaves the widest area (Databases, 860) its room at the window's minimum width.
            .navigationSplitViewColumnWidth(min: 190, ideal: 212, max: 220)
        } detail: {
            // Each area gets exactly the room beside the source list, as a window of its own would give it. A
            // table asks for more height than there is; left to choose, it pushes the area's top out of view.
            GeometryReader { proxy in
                AreaView(area: area, open: { router.area = $0 })
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                    .environment(\.openArea, { router.area = $0 })
            }
            // Ink for the areas only: the source list keeps the system's own colours, so a selected row's
            // label turns white on the selection as it should.
            .foregroundStyle(Theme.ink)
            .background(Theme.ground)
        }
        .navigationTitle("Paddock")
        .navigationSubtitle(model.statusLine)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Check a Site…") {
                    doctor.target = nil
                    router.area = .doctor
                    Task { await doctor.check() }
                }
                .help("Walk the path to a site and say what is wrong")
                StartStopButton()
            }
        }
        .tint(Theme.accent)
        .frame(minWidth: 1080, minHeight: 600)
        .background(VisibilityReporter { visible in
            visible ? model.beginWatching() : model.endWatching()
        })
        // Closing the window ends collecting, so dumps show in the page again.
        .onDisappear { Task { await dumps.close() } }
        // Dumps that arrive while Dumps is in front are seen; the rest are counted beside its name.
        .onChange(of: dumps.dumps.count) { count in
            if area == .dumps || count < seenDumps { seenDumps = count }
        }
        .onChange(of: router.area) { now in
            if now == .dumps { seenDumps = dumps.dumps.count }
        }
    }

    /// A count beside an area that has something wrong in it; nothing otherwise.
    private func badge(for area: MainArea) -> Int {
        switch area {
        // A crashed task is counted under Tasks, not again under its site.
        case .sites: return 0
        case .services: return model.overviewServices.filter { $0.state == .broken }.count
        case .tasks: return model.overviewTasks.filter { $0.state == .broken }.count
        case .mail: return mail.unread
        case .dumps: return area == .dumps ? 0 : max(0, dumps.dumps.count - seenDumps)
        default: return 0
        }
    }
}

/// Start when Paddock is stopped, Stop when it runs: the window's one primary action.
struct StartStopButton: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if model.isRunning {
            Button("Stop") { Task { await model.stop() } }
                .disabled(model.isBusy(.stop))
        } else {
            Button("Start") {
                Task { @MainActor in
                    guard AppDelegate.isLicenseAccepted else {
                        (NSApp.delegate as? AppDelegate)?.showLicenseAcceptance()
                        return
                    }
                    await model.start()
                }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(model.isBusy(.start))
        }
    }
}

/// The chosen area. The tool areas are the same views their own windows show.
private struct AreaView: View {
    let area: MainArea
    let open: (MainArea) -> Void

    var body: some View {
        switch area {
        case .overview: OverviewView(open: open)
        case .sites: SitesTab()
        case .services: ServicesTab()
        case .tasks: TasksTab()
        case .mail: MailView()
        case .logs: LogsView()
        case .dumps: DumpsView()
        case .databases: DatabasesView()
        case .devices: DevicesView()
        case .doctor: DoctorView()
        case .settings: SettingsArea()
        }
    }
}

// MARK: - Settings

/// What used to be the Settings window: General and PHP, chosen with the control every Mac app uses for
/// two views of one thing.
private struct SettingsArea: View {
    enum Pane: String, CaseIterable, Identifiable {
        case general = "General"
        case php = "PHP"
        var id: String { rawValue }
    }

    @SwiftUI.State private var pane: Pane = .general

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AreaHeader("Settings") {
                Picker("Settings", selection: $pane) {
                    ForEach(Pane.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            .padding([.top, .horizontal], 20)
            Group {
                switch pane {
                case .general: GeneralTab()
                case .php: PHPTab()
                }
            }
            .frame(maxWidth: 640, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

// MARK: - Overview

/// Everything Paddock runs and its state, at once: a lozenge for each site and service, a bar of how much
/// is running, then tables whose rows open their area.
struct OverviewView: View {
    @EnvironmentObject private var model: AppModel
    let open: (MainArea) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AreaHeader("Overview", summary: model.overviewSummary)
                if model.overviewItems.isEmpty {
                    EmptyOverview(open: open).padding(.top, 18)
                } else {
                    LozengeFlow(items: model.overviewLozenges).padding(.top, 14)
                    RunningBar(tally: model.overviewTally).padding(.top, 12)
                    HStack(alignment: .top, spacing: 22) {
                        OverviewPanel(title: "Sites", noun: "sites", items: model.overviewSites, action: { open(.sites) }) { item in
                            siteDetail(item)
                        }
                        OverviewPanel(title: "Services", noun: "services", items: model.overviewServices,
                                      action: { open(.services) }) { item in
                            stateDetail(item)
                        }
                        .frame(minWidth: 260, idealWidth: 320, maxWidth: 340)
                    }
                    .padding(.top, 26)
                    if !model.overviewTasks.isEmpty {
                        OverviewPanel(title: "Tasks", noun: "tasks", items: model.overviewTasks, action: { open(.tasks) }) { item in
                            stateDetail(item)
                        }
                        .padding(.top, 22)
                    }
                }
            }
            // Wide windows keep a name and its state within reach of each other.
            .frame(maxWidth: 980, alignment: .topLeading)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    /// The right-hand side of a service or task row: what is wrong, or what a row can add (a port).
    private func stateDetail(_ item: OverviewItem) -> some View {
        Text(item.info ?? item.detail ?? "running")
            .foregroundStyle(item.state == .broken ? Theme.badText : Theme.inkMuted)
            .lineLimit(1)
            .truncationMode(.tail)
            .help(item.info ?? item.detail ?? "running")
    }

    @ViewBuilder
    private func siteDetail(_ item: OverviewItem) -> some View {
        if let site = model.sites.first(where: { $0.host == item.title }) {
            let note = item.detail ?? (site.lan && model.status?.lan?.enabled == true ? "Shared" : "")
            HStack(spacing: 16) {
                Text("PHP \(site.php.description)").frame(width: 62, alignment: .leading)
                Text(site.secured ? "Secured" : "Plain").frame(width: 58, alignment: .leading)
                Text(note)
                    .fontWeight(item.state == .broken ? .semibold : .regular)
                    .foregroundStyle(item.state == .broken ? Theme.badText : Theme.ink)
                    .frame(width: 130, alignment: .leading)
                    .help(note)
            }
            .lineLimit(1)
            .truncationMode(.tail)
            .foregroundStyle(Theme.inkMuted)
        }
    }
}

/// What the Overview says before there is anything to show: what to do next, with the button that does it.
private struct EmptyOverview: View {
    @EnvironmentObject private var model: AppModel
    let open: (MainArea) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.isRunning ? "No sites yet." : "Paddock is stopped.")
                .font(.headline)
            Text(model.isRunning
                 ? "Put a project folder in your sites folder and it is served at <folder>.test."
                 : "Start it and every folder in your sites folder is served at <folder>.test.")
                .foregroundStyle(Theme.inkMuted)
            HStack {
                if model.isRunning {
                    if let folder = model.sitesFolder {
                        Button("Open Sites Folder") { NSWorkspace.shared.open(folder) }
                    }
                    Button("Add a Service…") { open(.services) }
                } else {
                    StartStopButton()
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.panelRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.panelRadius).stroke(Theme.line))
    }
}

/// A status lozenge: a pill in the state's colour with bold white text, and a mark for the states that
/// are not simply running, so state never rests on colour alone.
struct StatusLozenge: View {
    let item: OverviewItem

    var body: some View {
        HStack(spacing: 5) {
            if let symbol {
                Image(systemName: symbol).font(.system(size: 9, weight: .bold))
            }
            Text(item.label).font(.system(size: 11, weight: .bold)).lineLimit(1).truncationMode(.middle)
        }
        .foregroundStyle(Theme.onAccent)
        .padding(.horizontal, 11)
        .padding(.vertical, 3.5)
        .background(Capsule().fill(fill))
        .help(item.label)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(item.label), \(stateWord)"))
    }

    private var fill: Color {
        switch item.state {
        case .running: return Theme.ok
        case .broken: return Theme.bad
        case .stopped: return Theme.idle
        }
    }

    private var symbol: String? {
        switch item.state {
        case .running: return nil
        case .broken: return "exclamationmark"
        case .stopped: return "pause.fill"
        }
    }

    private var stateWord: String {
        switch item.state {
        case .running: return "running"
        case .broken: return "needs attention"
        case .stopped: return "stopped"
        }
    }
}

/// Lozenges in rows that wrap to the width they are given.
private struct LozengeFlow: View {
    let items: [OverviewItem]

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(items) { StatusLozenge(item: $0) }
        }
    }
}

/// Lays its subviews out left to right, wrapping to a new row when the width runs out. A subview wider
/// than a whole row is given the row's width, so it truncates instead of running off the edge.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 10_000
        let rows = arrange(subviews, width: width)
        let used = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width.map { min($0, 10_000) } ?? used, height: rows.last.map { $0.y + $0.height } ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(subviews, width: bounds.width) {
            for (index, x, width) in row.items {
                subviews[index].place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + row.y),
                                      proposal: ProposedViewSize(width: width, height: nil))
            }
        }
    }

    private struct Row { var items: [(Int, CGFloat, CGFloat)] = []; var width: CGFloat = 0; var height: CGFloat = 0; var y: CGFloat = 0 }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = [Row()]
        for (index, subview) in subviews.enumerated() {
            var size = subview.sizeThatFits(.unspecified)
            if size.width > width { size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            var row = rows[rows.count - 1]
            if !row.items.isEmpty, row.width + spacing + size.width > width {
                rows.append(Row(y: row.y + row.height + spacing))
                row = rows[rows.count - 1]
            }
            let x = row.items.isEmpty ? 0 : row.width + spacing
            row.items.append((index, x, size.width))
            row.width = x + size.width
            row.height = max(row.height, size.height)
            rows[rows.count - 1] = row
        }
        return rows
    }
}

/// How much of what Paddock runs is running, said twice: as a bar (green running, red needing attention,
/// the rest empty) and in words beneath it.
struct RunningBar: View {
    let tally: OverviewTally

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { proxy in
                let fractions = tally.fractions
                HStack(spacing: fractions.running > 0 && fractions.broken > 0 ? 1 : 0) {
                    Rectangle().fill(Theme.ok).frame(width: proxy.size.width * fractions.running)
                    Rectangle().fill(Theme.bad).frame(width: proxy.size.width * fractions.broken)
                    Spacer(minLength: 0)
                }
            }
            .frame(height: 12)
            .background(Theme.surface)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Theme.line))
            .accessibilityHidden(true)
            Text(tally.sentence).font(.caption).foregroundStyle(Theme.inkMuted)
        }
    }
}

/// One of the Overview's tables: a heading that opens its area, a row per item (what needs a look first),
/// and past eight rows one last row that opens the area for the rest. Every row opens the area, where the
/// buttons that act on it are.
private struct OverviewPanel<Detail: View>: View {
    static var rowLimit: Int { 8 }

    @EnvironmentObject private var model: AppModel
    let title: String
    let noun: String
    let items: [OverviewItem]
    let action: () -> Void
    @ViewBuilder let detail: (OverviewItem) -> Detail

    var body: some View {
        let shown = Array(items.prefix(Self.rowLimit))
        VStack(alignment: .leading, spacing: 8) {
            Button(action: action) {
                HStack(spacing: 4) {
                    Text(title).font(.system(size: 12, weight: .semibold))
                    Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                }
                .foregroundStyle(Theme.inkMuted)
            }
            .buttonStyle(.plain)
            .help("Open \(title)")
            VStack(spacing: 0) {
                if items.isEmpty {
                    Text("None yet.").foregroundStyle(Theme.inkMuted)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).padding(.vertical, 9)
                }
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                    HStack(spacing: 10) {
                        Button(action: action) {
                            HStack(spacing: 8) {
                                OverviewDot(state: item.state)
                                Text(item.title).fontWeight(item.kind == .site ? .semibold : .regular)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .layoutPriority(1)
                                Spacer(minLength: 12)
                                detail(item)
                                if item.action == nil {
                                    // The mark that a row goes somewhere.
                                    Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(Theme.lineStrong)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Open \(title)")
                        if let fix = item.action {
                            // What a restart can put right is put right here.
                            Button(fix.title) { Task { await model.perform(fix) } }
                                .controlSize(.small)
                                .disabled(model.isBusy(fix))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                }
                if items.count > shown.count {
                    Rectangle().fill(Theme.line).frame(height: 1)
                    Button(action: action) {
                        Text("All \(items.count) \(noun)")
                            .foregroundStyle(Theme.accentText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.panelRadius))
            .overlay(RoundedRectangle(cornerRadius: Theme.panelRadius).stroke(Theme.line))
        }
    }
}

/// The dot before a row: the same three shapes as the menu's status dot.
private struct OverviewDot: View {
    let state: OverviewItem.State

    var body: some View {
        switch state {
        case .running: StatusDot(state: .running).frame(width: 14, height: 14)
        case .broken: StatusDot(state: .blocked).frame(width: 14, height: 14)
        case .stopped: StatusDot(state: .stopped).frame(width: 14, height: 14)
        }
    }
}

// MARK: - Devices

/// Opening sites on a phone, tablet or second computer: the switch, the setup page as a code to scan,
/// and which sites are shared.
struct DevicesView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AreaHeader("Devices", summary: "Open sites on a phone, tablet or second computer on this network")

                Toggle("Share sites on this network", isOn: Binding(
                    get: { model.status?.lan?.enabled ?? false },
                    set: { on in Task { await model.perform(.lan(enabled: on)) } }))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .disabled(model.status == nil || model.isBusy(.lan(enabled: true)) || model.isBusy(.lan(enabled: false)))
                    .padding(.top, 18)

                if let lan = model.status?.lan, lan.enabled {
                    HStack(alignment: .top, spacing: 26) {
                        setup(lan)
                        sharedSites
                    }
                    .padding(.top, 20)
                } else {
                    Text("Off. Nothing on this Mac is reachable from the network.")
                        .foregroundStyle(Theme.inkMuted)
                        .padding(.top, 8)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder
    private func setup(_ lan: LanStatus) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Set up a device").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.inkMuted)
            VStack(alignment: .leading, spacing: 12) {
                if let url = model.lanURL, let code = LANSharePopover.qrCode(url) {
                    Image(nsImage: code).interpolation(.none).resizable().frame(width: 168, height: 168)
                        .accessibilityLabel("QR code for \(url)")
                    Text(url).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                    Text("Scan it on the device, then follow the page: install the certificate, turn on trust for it, and set the Wi-Fi proxy.")
                        .foregroundStyle(Theme.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Copy Setup Link") { model.copyLANLink(url) }
                } else {
                    Text(Messages.lanSummary(lan)).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .frame(width: 300, alignment: .leading)
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.panelRadius))
            .overlay(RoundedRectangle(cornerRadius: Theme.panelRadius).stroke(Theme.line))
        }
    }

    private var sharedSites: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Shared sites").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.inkMuted)
            VStack(spacing: 0) {
                if model.sites.isEmpty {
                    Text("No sites yet.").foregroundStyle(Theme.inkMuted)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).padding(.vertical, 9)
                }
                ForEach(Array(model.sites.enumerated()), id: \.element.name) { index, site in
                    if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                    Toggle(isOn: Binding(
                        get: { site.lan },
                        set: { on in Task { await model.perform(.lanSite(site: site.name, enabled: on)) } })) {
                        HStack {
                            Text(site.host)
                            Spacer()
                            Text(site.secured ? "https" : "http").foregroundStyle(Theme.inkMuted)
                        }
                    }
                    .toggleStyle(.checkbox)
                    .disabled(model.isBusy(.lanSite(site: site.name, enabled: true))
                              || model.isBusy(.lanSite(site: site.name, enabled: false)))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                }
            }
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.panelRadius))
            .overlay(RoundedRectangle(cornerRadius: Theme.panelRadius).stroke(Theme.line))
            Text("Only ticked sites can be opened from a device. Services, databases and mail stay on this Mac.")
                .font(.caption)
                .foregroundStyle(Theme.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 420, alignment: .leading)
    }
}
