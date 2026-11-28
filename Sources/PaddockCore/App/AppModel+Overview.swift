import Foundation

/// One thing Paddock runs, as the main window's Overview shows it: a site, a service or a site task.
public struct OverviewItem: Equatable, Identifiable, Sendable {
    public enum Kind: String, Sendable { case site, service, task }
    public enum State: String, Sendable {
        case running
        /// Wants attention: crashed, blocked, or a site one of whose tasks is.
        case broken
        /// Not running, by choice or not yet.
        case stopped
    }

    public let kind: Kind
    /// `blog.test`, `PostgreSQL 18`, `queue`.
    public let title: String
    /// What to say beside the title when it isn't simply running: `queue stopped`, `port in use`.
    public let detail: String?
    public let state: State
    public var id: String { "\(kind.rawValue):\(title):\(detail ?? "")" }

    public init(kind: Kind, title: String, detail: String? = nil, state: State) {
        self.kind = kind
        self.title = title
        self.detail = detail
        self.state = state
    }

    /// The words on its status lozenge: the title, then the detail when there is one.
    public var label: String { detail.map { "\(title) · \($0)" } ?? title }
}

/// How much of what Paddock runs is running, for the Overview's bar.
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
}

extension AppModel {
    /// Every site, then every service, then every site task, each with the state the Overview shows.
    public var overviewItems: [OverviewItem] {
        overviewSites + overviewServices + overviewTasks
    }

    public var overviewSites: [OverviewItem] {
        sites.map { site in
            let failed = (site.tasks?.tasks ?? []).first { Self.overviewState(of: $0.state) == .broken }
            if let failed {
                return OverviewItem(kind: .site, title: site.host, detail: "\(failed.name) stopped", state: .broken)
            }
            return OverviewItem(kind: .site, title: site.host, state: isServing ? .running : .stopped)
        }
    }

    public var overviewServices: [OverviewItem] {
        (status?.services ?? []).map { service in
            switch service.state {
            case .running:
                return OverviewItem(kind: .service, title: service.displayName, state: .running)
            case .starting:
                return OverviewItem(kind: .service, title: service.displayName, detail: "starting", state: .stopped)
            case .stopped:
                return OverviewItem(kind: .service, title: service.displayName, detail: "stopped", state: .stopped)
            case .crashed:
                return OverviewItem(kind: .service, title: service.displayName, detail: "crashed", state: .broken)
            case .portInUse:
                return OverviewItem(kind: .service, title: service.displayName, detail: "port in use", state: .broken)
            case .unavailable:
                return OverviewItem(kind: .service, title: service.displayName, detail: "unavailable", state: .broken)
            }
        }
    }

    public var overviewTasks: [OverviewItem] {
        sites.flatMap { site in
            (site.tasks?.tasks ?? []).map { task in
                let state = Self.overviewState(of: task.state)
                let detail: String? = switch state {
                case .running: nil
                case .broken: "stopped"
                case .stopped: Self.overviewDetail(of: task.state)
                }
                return OverviewItem(kind: .task, title: "\(task.name) · \(site.host)", detail: detail, state: state)
            }
        }
    }

    public var overviewTally: OverviewTally {
        let items = overviewItems
        return OverviewTally(running: items.filter { $0.state == .running }.count,
                             broken: items.filter { $0.state == .broken }.count,
                             stopped: items.filter { $0.state == .stopped }.count)
    }

    /// `3 sites · 5 services · 2 tasks`, leaving out what there is none of.
    public var overviewSummary: String {
        let parts = [(overviewSites.count, "site"), (overviewServices.count, "service"), (overviewTasks.count, "task")]
            .filter { $0.0 > 0 }
            .map { "\($0.0) \($0.1)\($0.0 == 1 ? "" : "s")" }
        return parts.isEmpty ? "Nothing yet" : parts.joined(separator: " · ")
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
