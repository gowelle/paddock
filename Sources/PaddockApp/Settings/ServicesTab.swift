import PaddockCore
import SwiftUI

/// The services Paddock runs (databases, cache, search, mail) and `Add Service…`. Plain; the model holds the logic.
struct ServicesTab: View {
    @EnvironmentObject private var model: AppModel
    /// The service whose `Create Database…` sheet is open.
    @SwiftUI.State private var databaseFor: String?
    @SwiftUI.State private var databaseName = ""
    /// The service whose **Write to .env…** sheet is open, and the site it will write into.
    @SwiftUI.State private var envFor: String?
    @SwiftUI.State private var envSite: String?
    /// The service whose details show; the first one until another is chosen.
    @SwiftUI.State private var selection: String?

    private var chosen: ServiceRow? {
        model.serviceRows.first { $0.id == selection } ?? model.serviceRows.first
    }

    /// `4 of 5 running`, or nothing to say yet.
    private var summary: String? {
        let services = model.overviewServices
        guard !services.isEmpty else { return nil }
        return "\(services.filter { $0.state == .running }.count) of \(services.count) running"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AreaHeader("Services", summary: summary) { addMenu }
            HStack(alignment: .top, spacing: 12) {
                MasterColumn {
                    ForEach(model.catalog.filter(\.isAdding)) { entry in
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text(verbatim: "Adding \(entry.title)…")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                    }
                    ForEach(model.serviceRows) { row in
                        MasterRow(state: row.health, title: row.name, detail: row.stateText,
                                  trailing: row.ports.first.map { String($0.port) },
                                  isSelected: row.id == chosen?.id) { selection = row.id }
                    }
                    if model.serviceRows.isEmpty && !model.catalog.contains(where: \.isAdding) {
                        Caption("No services yet.").padding(10)
                    }
                }
                Group {
                    if let row = chosen {
                        ServiceDetailView(row: row, createDatabase: {
                            databaseName = ""
                            databaseFor = row.id
                        }, writeEnv: {
                            envSite = model.sites.first?.name
                            envFor = row.id
                        })
                    } else {
                        Text("Add a database, cache, search, object storage or mail service with Add Service. Each runs on this Mac only and gives you the .env lines a Laravel app needs.")
                            .foregroundStyle(Theme.inkMuted)
                            .frame(maxWidth: 380)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .tableSurface()
            }

            if let notice = model.serviceNotice {
                Caption(notice)
            }
            DismissibleErrorLine()
        }
        .padding(20)
        .task { await model.loadCatalog() }
        // Leaving the tab (or the window closing) withdraws an unanswered question.
        .onDisappear { model.cancelRemoveAndDeleteData() }
        // The buttons get the question as it was presented: hiding the dialog (before or after a button runs)
        // only hides it; Cancel and Escape cancel it, and confirming hands its token back.
        .confirmationDialog(model.dataDeletionRequest?.title ?? "", isPresented: Binding(
            get: { model.dataDeletionRequest != nil },
            set: { if !$0 { model.hideDataDeletionQuestion() } }),
            titleVisibility: .visible, presenting: model.dataDeletionRequest) { request in
            Button("Remove and Delete Data", role: .destructive) { model.confirmRemoveAndDeleteData(request) }
            Button("Cancel", role: .cancel) { model.cancelRemoveAndDeleteData() }
        } message: { request in
            Text(verbatim: request.message)
        }
        .sheet(isPresented: Binding(get: { databaseFor != nil }, set: { if !$0 { databaseFor = nil } })) {
            createDatabaseSheet
        }
        .sheet(isPresented: Binding(get: { envFor != nil }, set: { if !$0 { envFor = nil } })) {
            writeEnvSheet
        }
    }

    private var addMenu: some View {
        Menu {
            ForEach(model.catalog) { entry in
                Button {
                    Task { await model.addService(kind: entry.kind, version: entry.version) }
                } label: {
                    Text(verbatim: "\(entry.title) (\(entry.licence))"
                         + (entry.unavailableReason.map { " \u{2014} \($0)" } ?? ""))
                }
                .disabled(entry.isAdding || entry.unavailableReason != nil)
            }
            if model.catalog.isEmpty {
                Text("No services available")
            }
        } label: {
            Label("Add Service", systemImage: "plus").labelStyle(.titleAndIcon)
        }
        .menuStyle(.button)
        .buttonStyle(.bordered)
        .tint(Theme.ink)
        .fixedSize()
    }

    private var createDatabaseSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: "Create a database in \(model.serviceRows.first { $0.id == databaseFor }?.name ?? "")")
                .font(.headline)
            TextField("Name", text: $databaseName)
                .textFieldStyle(.roundedBorder)
            Caption("Letters, numbers and underscores.")
            HStack {
                Spacer()
                Button("Cancel") { databaseFor = nil }
                    .keyboardShortcut(.cancelAction)
                Button("Create") {
                    if let id = databaseFor {
                        let name = databaseName
                        databaseFor = nil
                        Task { await model.createDatabase(in: id, named: name) }
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!AppModel.isValidDatabaseName(databaseName))
            }
        }
        .padding(20)
        .frame(width: 360)
    }

    private var writeEnvSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: "Wire \(model.serviceRows.first { $0.id == envFor }?.name ?? "") into a site's .env")
                .font(.headline)
            if model.sites.isEmpty {
                Caption("No sites yet.")
            } else {
                Picker("Site", selection: $envSite) {
                    ForEach(model.sites) { site in
                        Text(verbatim: site.host).tag(Optional(site.name))
                    }
                }
                .fixedSize()
            }
            HStack {
                Spacer()
                Button("Cancel") { envFor = nil }
                    .keyboardShortcut(.cancelAction)
                Button("Write") {
                    guard let id = envFor, let name = envSite,
                          let site = model.sites.first(where: { $0.name == name }) else { return }
                    envFor = nil
                    Task { await model.writeEnv(id, into: site) }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(envSite == nil)
            }
        }
        .padding(20)
        .frame(width: 360)
    }
}

/// Everything about one service: its state and actions, where to connect, where its data is, and the
/// `.env` lines for a Laravel app.
struct ServiceDetailView: View {
    @EnvironmentObject private var model: AppModel
    let row: ServiceRow
    let createDatabase: () -> Void
    let writeEnv: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                ForEach(row.notes, id: \.self) { Caption($0) }

                DetailSection("Connect") {
                    ForEach(row.ports) { port in
                        DetailField(row.ports.count == 1 ? "Address" : port.name.uppercased()) {
                            Text(verbatim: port.address)
                                .font(.system(size: 12, design: .monospaced))
                                .textSelection(.enabled)
                            CopyButton(text: port.address, help: "Copy \(port.address)")
                        }
                    }
                    if row.ports.isEmpty { Caption("This service listens on no port.") }
                }

                DetailSection("About") {
                    DetailField("Version") {
                        Text(verbatim: row.version)
                        if let newer = row.updateAvailable {
                            Text(verbatim: "\(newer) is available").foregroundStyle(Theme.inkMuted)
                        }
                    }
                    DetailField("Data folder") {
                        Text(verbatim: GeneralTab.abbreviated(row.dataURL.path))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([row.dataURL]) }
                            .buttonStyle(.link)
                            .foregroundStyle(Theme.accentText)
                    }
                    DetailField("Starts with Paddock") {
                        Text(row.startsWithPaddock ? "Yes" : "No, start it here when you need it")
                    }
                }

                if row.canCreateDatabase {
                    DetailSection("Databases") {
                        HStack(spacing: 10) {
                            Button("Create Database…", action: createDatabase)
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            Button("Browse in Databases") { MainRouter.shared.open(.databases) }
                                .buttonStyle(.link)
                                .foregroundStyle(Theme.accentText)
                        }
                    }
                }

                if !row.env.isEmpty || !row.secretEnvNames.isEmpty {
                    DetailSection(".env for a Laravel app") {
                        if !row.env.isEmpty { CodeBlock(lines: row.env) }
                        if !row.secretEnvNames.isEmpty {
                            Caption("\(row.secretEnvNames.joined(separator: ", ")) \(row.secretEnvNames.count == 1 ? "holds a secret and is" : "hold secrets and are") left out here. Copy .env and Write to .env… include \(row.secretEnvNames.count == 1 ? "it" : "them").")
                        }
                        HStack(spacing: 8) {
                            Button("Copy .env") { Task { await model.copyEnv(row.id) } }
                            Button("Write to .env…", action: writeEnv)
                                .disabled(model.sites.isEmpty)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            StatusDot(state: row.health.dot).frame(width: 14, height: 14)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: row.name).font(Theme.heading(17))
                Text(verbatim: row.stateText)
                    .foregroundStyle(row.health == .broken ? Theme.badText : Theme.inkMuted)
            }
            Spacer(minLength: 12)
            HStack(spacing: 6) {
                if row.canStop {
                    Button("Stop") { Task { await model.stopService(row.id) } }
                } else {
                    Button("Start") { Task { await model.startService(row.id) } }
                        .disabled(!row.canStart)
                }
                Button("Restart") { Task { await model.restartService(row.id) } }
                    .disabled(!row.canStop)
                if let version = row.updateAvailable {
                    Button {
                        Task { await model.updateService(row.id) }
                    } label: {
                        if model.isBusy(.serviceUpdate(name: row.id)) {
                            HStack(spacing: 4) {
                                ProgressView().controlSize(.mini)
                                Text(verbatim: "Updating…")
                            }
                        } else {
                            Text(verbatim: "Update to \(version)")
                        }
                    }
                    .help("Download \(row.name) \(version) and switch to it")
                }
                if row.canOpen {
                    Button("Open") {
                        if row.opensMailWindow {
                            MainRouter.shared.open(.mail)
                        } else {
                            model.openService(row.id)
                        }
                    }
                }
                Button("Open Log") { model.openServiceLog(row.id) }
                // Removing is rare and final: it is all this menu holds.
                Menu {
                    Button("Remove (Keep Data)") { Task { await model.removeService(row.id, deleteData: false) } }
                    Button("Remove and Delete Data…") { model.askToRemoveAndDeleteData(row.id) }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .menuIndicator(.hidden)
                .fixedSize()
                .help("More actions for \(row.name)")
                .accessibilityLabel(Text("More actions for \(row.name)"))
            }
            .buttonStyle(.bordered)
            .disabled(isBusy)
        }
    }

    private var isBusy: Bool {
        [Request.serviceStart(name: row.id), .serviceStop(name: row.id), .serviceRestart(name: row.id),
         .serviceRemove(name: row.id, deleteData: false), .serviceRemove(name: row.id, deleteData: true),
         .serviceEnv(id: row.id), .serviceUpdate(name: row.id)]
            .contains(where: model.isBusy)
    }
}

/// The error line at the foot of the Services and Tasks tabs, with a button to dismiss it (an error stays until
/// dismissed, replaced, or the same action succeeds).
struct DismissibleErrorLine: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if let error = model.lastError {
            HStack(alignment: .firstTextBaseline) {
                VerbatimErrorText(text: error)
                Spacer()
                Button("Dismiss") { model.dismissError() }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
            }
        }
    }
}

/// The quiet error line's look, with the text shown exactly as given (no Markdown, no localisation).
struct VerbatimErrorText: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(.caption)
            .foregroundStyle(Theme.inkMuted)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }
}
