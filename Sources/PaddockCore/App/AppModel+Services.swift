import Foundation

/// One added service as the Services section shows it.
public struct ServiceRow: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    /// As `paddock service list` says it: `running`, `port in use by Herd`…
    public let stateText: String
    /// `1025 (smtp), 8025 (http)`: the main port first.
    public let portText: String
    /// Its last add's notice and its recipe's notes, one sentence each.
    public let notes: [String]
    public let canStart: Bool
    public let canStop: Bool
    /// It has a page (Mail's inbox) and runs.
    public let canOpen: Bool
    /// Its page is Paddock's own Mail window, not one for the browser.
    public let opensMailWindow: Bool
    /// A database server (PostgreSQL, MySQL), while it runs.
    public let canCreateDatabase: Bool
    /// A newer version of its series `Update` would switch to; nil when it is up to date.
    public let updateAvailable: String?
    /// Running, wanting attention, or stopped: what its dot shows.
    public let health: OverviewItem.State
    /// `18.6`.
    public let version: String
    /// Each port it listens on, the main one first.
    public let ports: [ServicePortRow]
    /// The `.env` lines a Laravel app needs, less the secret ones.
    public let env: [String]
    /// The `.env` names left out of `env` because their values are secrets; `Copy .env` includes them.
    public let secretEnvNames: [String]
    /// Where its data is kept, for display.
    public let dataFolder: String
    /// The same folder, to show in Finder.
    public let dataURL: URL
    /// It starts when Paddock does.
    public let startsWithPaddock: Bool
}

/// One port of a service: what it is for, and where a client connects.
public struct ServicePortRow: Identifiable, Equatable, Sendable {
    public var id: String { name }
    /// `main`, `smtp`, `http`.
    public let name: String
    public let port: Int
    /// `127.0.0.1:5432`.
    public var address: String { "127.0.0.1:\(port)" }
}

/// The `Remove and Delete Data…` question as the dialog presents it; confirming hands it back whole.
public struct DataDeletionRequest: Identifiable, Equatable, Sendable {
    public var id: UUID { token }
    public let serviceID: String
    /// The service's name (`PostgreSQL 18`).
    public let name: String
    public let title: String
    /// That the data folder is deleted for good.
    public let message: String
    /// Issued with the question; confirms only that question, once.
    public let token: UUID

    public init(serviceID: String, name: String, title: String, message: String, token: UUID) {
        self.serviceID = serviceID
        self.name = name
        self.title = title
        self.message = message
        self.token = token
    }
}

/// One entry of `Add Service…`: a series of a kind of service.
public struct CatalogRow: Identifiable, Equatable, Sendable {
    public var id: String { "\(kind) \(version)" }
    public let kind: String
    /// The series to ask for (`18`).
    public let version: String
    /// `PostgreSQL 18.7.0`
    public let title: String
    public let licence: String
    /// An add of it is in flight.
    public let isAdding: Bool
    /// Why this Mac can't run it (the add would be refused with this); nil when it can.
    public let unavailableReason: String?
}

extension AppModel {
    // MARK: - Derived

    /// The kinds whose recipes can create a database.
    static let databaseKinds: Set<String> = ["postgres", "mysql"]

    public var serviceRows: [ServiceRow] {
        (status?.services ?? []).map { service in
            let running = service.state == .running
            let stoppable: Bool
            switch service.state {
            case .running, .starting: stoppable = true
            default: stoppable = false
            }
            let startable: Bool
            switch service.state {
            case .stopped, .crashed, .portInUse: startable = true
            default: startable = false
            }
            let notes = ([service.notice].compactMap { $0 } + (service.notes ?? []))
                .compactMap { Messages.printable($0, limit: 200) }
            let health: OverviewItem.State
            switch service.state {
            case .running: health = .running
            case .starting, .stopped: health = .stopped
            case .crashed, .portInUse, .unavailable: health = .broken
            }
            let ports = service.ports.sorted { a, b in
                if a.value == service.mainPort { return true }
                if b.value == service.mainPort { return false }
                return a.value < b.value
            }.map { ServicePortRow(name: $0.key, port: $0.value) }
            return ServiceRow(id: service.id, name: service.name, stateText: Messages.serviceState(service.state),
                              portText: Messages.servicePorts(service), notes: notes,
                              canStart: startable, canStop: stoppable, canOpen: running && service.openURL != nil,
                              opensMailWindow: running && service.kind == "mail",
                              canCreateDatabase: running && Self.databaseKinds.contains(service.kind),
                              updateAvailable: service.updateAvailable,
                              health: health, version: service.version, ports: ports,
                              env: service.env.compactMap { Messages.printable($0, limit: 300) },
                              secretEnvNames: service.secretEnvNames ?? [],
                              dataFolder: Messages.displayName(service.dataPath, limit: 256) ?? "?",
                              dataURL: URL(fileURLWithPath: service.dataPath),
                              startsWithPaddock: service.autostart)
        }
    }

    /// Every series of every kind, newest first within a kind.
    public var catalog: [CatalogRow] {
        catalogEntries.flatMap { entry in
            entry.series.map { series in
                CatalogRow(kind: entry.kind, version: series.series, title: "\(entry.displayName) \(series.version)",
                           licence: entry.licence, isAdding: isAdding(kind: entry.kind, version: series.series),
                           unavailableReason: series.unavailableReason)
            }
        }
    }

    public func isAdding(kind: String, version: String?) -> Bool {
        isBusy(.serviceAdd(kind: kind, version: version))
    }

    /// The question `Remove and Delete Data…` asks, while it is shown: its title names the service.
    public var deleteDataQuestion: String? { dataDeletionRequest?.title }

    /// The rule the daemon applies (`ServiceManager.isValidDatabaseName`).
    public static func isValidDatabaseName(_ name: String) -> Bool {
        ServiceManager.isValidDatabaseName(name)
    }

    private func serviceName(_ id: String) -> String {
        status?.services.first { $0.id == id }?.name ?? id
    }

    // MARK: - Actions

    /// Lists what can be added (a read; the menu calls it when it appears).
    public func loadCatalog() async {
        if case .catalog(let entries)? = await send(.serviceCatalog, timeout: 30) { catalogEntries = entries }
    }

    /// Downloads (if needed), sets up and starts a service. It may take minutes: the add has its own request,
    /// so polling and other actions go on meanwhile, and `isAdding` says it is in flight.
    public func addService(kind: String, version: String?) async {
        await serviceAction(.serviceAdd(kind: kind, version: version), timeout: 3600)
    }

    public func startService(_ id: String) async { await serviceAction(.serviceStart(name: id)) }
    public func stopService(_ id: String) async { await serviceAction(.serviceStop(name: id)) }
    public func restartService(_ id: String) async { await serviceAction(.serviceRestart(name: id)) }

    /// Downloads the newest version of the service's series and switches to it, as `paddock service update`
    /// does: it may take an hour, so the row says it is busy meanwhile.
    public func updateService(_ id: String) async {
        let before = status?.services.first { $0.id == id }
        guard case .ok(let after)? = await act(.serviceUpdate(name: id), timeout: 3600) else {
            await refresh()
            return
        }
        let updated = after.services.first { $0.id == id }
        let name = updated?.name ?? before?.name ?? id
        if let version = updated?.version, version != before?.version {
            showNotice("\(name) now runs \(version).")
        } else if let version = before?.version {
            showNotice("\(name) is up to date (\(version)).")
        }
        await refresh()
    }

    /// `Remove and Delete Data…`: issues the question, with a token only its confirmation can use.
    public func askToRemoveAndDeleteData(_ id: String) {
        let folder = status?.services.first { $0.id == id }.map { Messages.displayName($0.dataPath, limit: 256) ?? "?" }
        let name = serviceName(id)
        let request = DataDeletionRequest(
            serviceID: id, name: name, title: "Remove \(name) and delete its data?",
            message: "Its data folder\(folder.map { ", \($0)," } ?? "") will be deleted. The data can't be recovered.",
            token: UUID())
        dataDeletionGrant = request
        dataDeletionRequest = request
    }

    /// The dialog went away by itself (as it does after any button): hides the question, nothing more.
    public func hideDataDeletionQuestion() {
        dataDeletionRequest = nil
    }

    /// Cancel, Escape, or the tab or window going away: the question's token can no longer delete anything.
    public func cancelRemoveAndDeleteData() {
        dataDeletionRequest = nil
        dataDeletionGrant = nil
    }

    /// The user confirmed `request`, as the dialog presented it. Deletes only for the question the model issued
    /// last, not yet used or cancelled (checked and used up at once, whatever has hidden the dialog); the removal
    /// runs in the returned task. Nil, doing nothing, otherwise.
    @discardableResult
    public func confirmRemoveAndDeleteData(_ request: DataDeletionRequest) -> Task<Void, Never>? {
        guard let grant = dataDeletionGrant, grant == request else { return nil }
        dataDeletionGrant = nil
        dataDeletionRequest = nil
        return Task { await self.remove(request.serviceID, deleteData: true) }
    }

    /// Removes the service, keeping its data unless `deleteData`, which needs the question about this very service
    /// still open (used up here).
    public func removeService(_ id: String, deleteData: Bool) async {
        if deleteData {
            guard dataDeletionGrant?.serviceID == id else { return }
            dataDeletionGrant = nil
            dataDeletionRequest = nil
        }
        await remove(id, deleteData: deleteData)
    }

    private func remove(_ id: String, deleteData: Bool) async {
        let name = serviceName(id)
        if case .removed(let path, _)? = await act(.serviceRemove(name: id, deleteData: deleteData)) {
            showNotice(Messages.serviceRemoved(name, dataPath: path, deletedData: deleteData))
        }
        await refresh()
    }

    /// Fetches the service's full `.env` lines (secrets included) now and puts them on the pasteboard, marked
    /// concealed when they hold a secret; they are kept nowhere else.
    public func copyEnv(_ id: String) async {
        let service = status?.services.first { $0.id == id }
        let name = service?.name ?? id
        if case .envLines(let lines)? = await act(.serviceEnv(id: id), timeout: 30) {
            // Not knowing (the service isn't in the last status) counts as holding a secret.
            copyText?(lines.joined(separator: "\n") + "\n", service.map { !($0.secretEnvNames ?? []).isEmpty } ?? true)
            showNotice("Copied the .env lines of \(name).")
        }
    }

    /// Writes the service's full `.env` lines into `site`'s `.env`, updating its keys in place. The notice names
    /// the keys that changed; no value is shown or kept.
    public func writeEnv(_ id: String, into site: Site) async {
        let name = serviceName(id)
        guard case .envLines(let lines)? = await act(.serviceEnv(id: id), timeout: 30) else { return }
        do {
            let result = try EnvFile.wire(lines, intoSiteAt: site.path)
            showNotice(Messages.envWiringResult(result, service: name, host: site.host))
        } catch let problem as EnvFile.Problem {
            showNotice(Messages.envWiringProblem(problem, host: site.host))
        } catch {
            showNotice(Messages.couldntWriteEnvFile(site.host, reason: error.localizedDescription))
        }
    }

    public func openService(_ id: String) {
        guard let row = serviceRows.first(where: { $0.id == id }), row.canOpen,
              let page = status?.services.first(where: { $0.id == id })?.openURL, let url = URL(string: page) else { return }
        openItem?(url)
    }

    /// Shows the service's log (in the Logs window, where the app has one); says so when there is none yet.
    public func openServiceLog(_ id: String) {
        guard let row = serviceRows.first(where: { $0.id == id }), let paths = logPaths else { return }
        let log = paths.serviceLog(id)
        guard FileManager.default.fileExists(atPath: log.path) else {
            showNotice("\(row.name) hasn't written a log yet.", tasks: false)
            return
        }
        show(log: log)
    }

    /// Creates a database in a running PostgreSQL; a name the daemon would refuse is refused here first.
    public func createDatabase(in id: String, named database: String) async {
        // One action per service, whatever the name typed: creating any database there clears its earlier error.
        let key = "create database in \(id)"
        guard Self.isValidDatabaseName(database) else {
            showError(Messages.serviceError(.invalidParameter(parameter: "database", value: database)), from: key)
            return
        }
        if case .databaseCreated(let created, let existed, _)? = await act(
            .serviceCreateDatabase(name: id, database: database), timeout: 120, errorKey: key) {
            showNotice(Messages.databaseCreated(created, in: serviceName(id), alreadyExisted: existed))
        }
        await refresh()
    }

    // MARK: - Pieces

    private func serviceAction(_ request: Request, timeout: TimeInterval = 600) async {
        _ = await act(request, timeout: timeout)
        await refresh()
    }
}
