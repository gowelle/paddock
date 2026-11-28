import Foundation

/// What the Overview can do about an item where it is shown, without going to its area.
public enum OverviewAction: Equatable, Sendable {
    case restartTask(site: String, task: String)
    case restartService(name: String)

    /// The word on its button.
    public var title: String { "Restart" }
}

/// One thing Paddock runs, as the main window's Overview shows it: a site, a service or a site task.
public struct OverviewItem: Equatable, Identifiable, Sendable {
    public enum Kind: String, Sendable { case site, service, task }
    public enum State: String, Sendable {
        case running
        /// Wants attention: crashed, blocked, or a site one of whose tasks is.
        case broken
        /// Not running, by choice or not yet.
        case stopped

        /// Broken first, then stopped, then running: what needs a look leads.
        var order: Int {
            switch self {
            case .broken: return 0
            case .stopped: return 1
            case .running: return 2
            }
        }
    }

    public let kind: Kind
    /// `blog.test`, `PostgreSQL 18`, `queue · shop.test`.
    public let title: String
    /// What to say beside the title when it isn't simply running: `queue crashed`, `port in use`.
    public let detail: String?
    /// What a table row adds that a lozenge has no room for: a service's port, why a task crashed.
    public let info: String?
    public let state: State
    /// The fix offered on the row itself, for the things a restart can put right.
    public let action: OverviewAction?
    public var id: String { "\(kind.rawValue):\(title):\(detail ?? "")" }

    public init(kind: Kind, title: String, detail: String? = nil, info: String? = nil, state: State,
                action: OverviewAction? = nil) {
        self.kind = kind
        self.title = title
        self.detail = detail
        self.info = info
        self.state = state
        self.action = action
    }

    /// The words on its status lozenge: the title, then the detail when there is one.
    public var label: String { detail.map { "\(title) · \($0)" } ?? title }
}

/// How much of what Paddock runs is running, for the Overview's bar. Each thing is counted once: a site
/// whose task crashed is one crashed task, not a broken site as well.
public struct OverviewTally: Equatable, Sendable {
    public let running: Int
    public let broken: Int
    public let stopped: Int
    public var total: Int { running + broken + stopped }

    public init(running: Int, broken: Int, stopped: Int) {
        self.running = running
        self.broken = broken
        self.stopped = stopped
    }

    /// The share of the bar each state takes; all zero when there is nothing to show.
    public var fractions: (running: Double, broken: Double) {
        guard total > 0 else { return (0, 0) }
        return (Double(running) / Double(total), Double(broken) / Double(total))
    }

    /// `8 of 11 running · 1 needs attention · 2 stopped`, leaving out what there is none of.
    public var sentence: String {
        guard total > 0 else { return "Nothing is running." }
        var parts = ["\(running) of \(total) running"]
        if broken > 0 { parts.append("\(broken) need\(broken == 1 ? "s" : "") attention") }
        if stopped > 0 { parts.append("\(stopped) stopped") }
        return parts.joined(separator: " · ")
    }
}

extension AppModel {
    /// Lozenges show at most this many items one by one; past it, the running ones are summed by kind.
    public static let overviewLozengeLimit = 12

    /// Every site, then every service, then every site task, each with the state the Overview shows.
    public var overviewItems: [OverviewItem] {
        overviewSites + overviewServices + overviewTasks
    }

    /// Sites, what needs a look first. A site one of whose tasks crashed says which.
    public var overviewSites: [OverviewItem] {
        Self.sorted(sites.map { site in
            let failed = (site.tasks?.tasks ?? []).first { Self.overviewState(of: $0.state) == .broken }
            if let failed {
                return OverviewItem(kind: .site, title: site.host, detail: "\(failed.name) crashed", state: .broken)
            }
            return OverviewItem(kind: .site, title: site.host, state: isServing ? .running : .stopped)
        })
    }

    public var overviewServices: [OverviewItem] {
        Self.sorted((status?.services ?? []).map { service in
            let port = service.mainPort.map { "port \($0)" }
            switch service.state {
            case .running:
                return OverviewItem(kind: .service, title: service.displayName, info: port, state: .running)
            case .starting:
                return OverviewItem(kind: .service, title: service.displayName, detail: "starting", state: .stopped)
            case .stopped:
                return OverviewItem(kind: .service, title: service.displayName, detail: "stopped", state: .stopped)
            case .crashed:
                return OverviewItem(kind: .service, title: service.displayName, detail: "crashed", state: .broken,
                                    action: .restartService(name: service.name))
            case .portInUse(let holder):
                return OverviewItem(kind: .service, title: service.displayName, detail: "port in use",
                                    info: "port in use by \(holder)", state: .broken)
            case .unavailable(let reason):
                return OverviewItem(kind: .service, title: service.displayName, detail: "unavailable", info: reason,
                                    state: .broken)
            }
        })
    }

    public var overviewTasks: [OverviewItem] {
        Self.sorted(sites.flatMap { site in
            (site.tasks?.tasks ?? []).map { task in
                let title = "\(task.name) · \(site.host)"
                switch task.state {
                case .running, .alreadyRunning:
                    return OverviewItem(kind: .task, title: title, state: .running)
                case .crashed(let reason):
                    return OverviewItem(kind: .task, title: title, detail: "crashed", info: reason, state: .broken,
                                        action: .restartTask(site: site.name, task: task.name))
                default:
                    return OverviewItem(kind: .task, title: title, detail: Self.overviewDetail(of: task.state),
                                        state: .stopped)
                }
            }
        })
    }

    /// What the lozenge row shows: sites and services (a crashed task shows on its site). Up to
    /// `overviewLozengeLimit` items each get a lozenge; past that, the running ones become one per kind
    /// (`37 sites running`), so what needs a look is never lost in a wall of green.
    public var overviewLozenges: [OverviewItem] {
        let items = Self.sorted(overviewSites + overviewServices)
        guard items.count > Self.overviewLozengeLimit else { return items }
        var shown = items.filter { $0.state != .running }
        for (kind, word) in [(OverviewItem.Kind.site, "site"), (.service, "service")] {
            let running = items.filter { $0.kind == kind && $0.state == .running }.count
            if running > 0 {
                shown.append(OverviewItem(kind: kind, title: "\(running) \(word)\(running == 1 ? "" : "s") running",
                                          state: .running))
            }
        }
        return shown
    }

    /// Each site, service and task once. A site counts as running or stopped; its crashed task is the
    /// thing that needs attention.
    public var overviewTally: OverviewTally {
        let siteStates = sites.map { _ in isServing ? OverviewItem.State.running : .stopped }
        let states = siteStates + overviewServices.map(\.state) + overviewTasks.map(\.state)
        return OverviewTally(running: states.filter { $0 == .running }.count,
                             broken: states.filter { $0 == .broken }.count,
                             stopped: states.filter { $0 == .stopped }.count)
    }

    /// `3 sites · 5 services · 2 tasks`, leaving out what there is none of.
    public var overviewSummary: String {
        let parts = [(overviewSites.count, "site"), (overviewServices.count, "service"), (overviewTasks.count, "task")]
            .filter { $0.0 > 0 }
            .map { "\($0.0) \($0.1)\($0.0 == 1 ? "" : "s")" }
        return parts.isEmpty ? "Nothing yet" : parts.joined(separator: " · ")
    }

    /// Does what a row's button offers.
    public func perform(_ action: OverviewAction) async {
        switch action {
        case .restartTask(let site, let task): await restartTask(site: site, task: task)
        case .restartService(let name): await perform(.serviceRestart(name: name))
        }
    }

    /// Whether that action is under way, so its button can wait.
    public func isBusy(_ action: OverviewAction) -> Bool {
        switch action {
        case .restartTask(let site, let task): return isBusy(.taskRestart(site: site, task: task))
        case .restartService(let name): return isBusy(.serviceRestart(name: name))
        }
    }

    /// Broken, then stopped, then running; the order given within each.
    static func sorted(_ items: [OverviewItem]) -> [OverviewItem] {
        items.enumerated().sorted { ($0.element.state.order, $0.offset) < ($1.element.state.order, $1.offset) }
            .map(\.element)
    }

    static func overviewState(of state: TaskState) -> OverviewItem.State {
        switch state {
        case .running, .alreadyRunning: return .running
        case .crashed: return .broken
        default: return .stopped
        }
    }

    static func overviewDetail(of state: TaskState) -> String {
        switch state {
        case .starting: return "starting"
        case .waitingForApproval: return "needs approval"
        case .stopping: return "stopping"
        default: return "stopped"
        }
    }
}
