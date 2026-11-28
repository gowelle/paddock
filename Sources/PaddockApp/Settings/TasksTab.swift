import PaddockCore
import SwiftUI

/// Each site's own commands from its `paddock.json` (queue worker, scheduler…) and the approval prompt. Plain;
/// the model holds the logic.
struct TasksTab: View {
    @EnvironmentObject private var model: AppModel
    /// The site whose tasks show; until one is chosen, the one that most needs a look.
    @SwiftUI.State private var selection: String?

    private var chosen: SiteTasksSection? {
        model.taskSites.first { $0.id == selection } ?? model.firstTaskSite
    }

    /// `2 of 3 running`, or what tasks are when there are none.
    private var summary: String {
        let tasks = model.overviewTasks
        guard !tasks.isEmpty else { return "Commands a site keeps running, from its paddock.json" }
        return "\(tasks.filter { $0.state == .running }.count) of \(tasks.count) running"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AreaHeader("Tasks", summary: summary)
            HStack(alignment: .top, spacing: 12) {
                MasterColumn {
                    ForEach(model.taskSites) { section in
                        MasterRow(state: section.health, title: section.site, detail: section.summary,
                                  isSelected: section.id == chosen?.id) { selection = section.id }
                    }
                    if model.taskSites.isEmpty { Caption("No sites yet.").padding(10) }
                }
                Group {
                    if let section = chosen {
                        SiteTasksView(section: section)
                    } else {
                        Text("A site can keep commands running beside it: a queue worker, the scheduler, a websocket server. Put a folder in your sites folder to begin.")
                            .foregroundStyle(Theme.inkMuted)
                            .frame(maxWidth: 380)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .tableSurface()
            }
            if let notice = model.taskNotice { Caption(notice) }
            DismissibleErrorLine()
        }
        .padding(20)
        .sheet(isPresented: Binding(get: { model.approvalSite != nil }, set: { if !$0 { model.dismissApproval() } })) {
            ApprovalSheet()
                .environmentObject(model)
        }
    }
}

/// Everything about one site's tasks: what needs the user (approval, a broken file, no file yet), each task
/// with its command and log, and the forwarding in effect.
struct SiteTasksView: View {
    @EnvironmentObject private var model: AppModel
    let section: SiteTasksSection

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .center, spacing: 10) {
                    StatusDot(state: section.health.dot).frame(width: 14, height: 14)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: section.site).font(Theme.heading(17))
                        Text(verbatim: section.folder)
                            .foregroundStyle(Theme.inkMuted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    }
                    Spacer(minLength: 12)
                    if section.canCreateStarterFile {
                        Button("Create paddock.json") { Task { await model.createStarterFile(site: section.site) } }
                            .disabled(model.isBusy(.tasksInit(site: section.site)))
                    }
                    if section.canRevoke {
                        Button("Turn Off Tasks") { Task { await model.revokeTasks(site: section.site) } }
                            .disabled(model.isBusy(.tasksRevoke(site: section.site)))
                            .help("Stop this site's tasks and withdraw your approval of its paddock.json")
                    }
                }
                .buttonStyle(.bordered)

                if let problem = section.problem {
                    Text(verbatim: problem)
                        .foregroundStyle(Theme.badText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if section.needsApproval {
                    HStack(spacing: 12) {
                        Text(verbatim: "paddock.json has commands waiting for your approval. Nothing in it runs until you approve.")
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Button("Review…") { Task { await model.showApproval(site: section.site) } }
                            .buttonStyle(.borderedProminent)
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: Theme.panelRadius).fill(Theme.ground))
                    .overlay(RoundedRectangle(cornerRadius: Theme.panelRadius).stroke(Theme.line))
                }

                if section.tasks.isEmpty {
                    if section.canCreateStarterFile {
                        Caption("This site has no paddock.json. Create one to keep a queue worker, the scheduler or a websocket server running whenever Paddock is.")
                    }
                } else {
                    DetailSection(section.tasks.count == 1 ? "1 task" : "\(section.tasks.count) tasks") {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(section.tasks.enumerated()), id: \.element.id) { index, task in
                                if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                                TaskRowView(task: task)
                            }
                        }
                        .overlay(RoundedRectangle(cornerRadius: Theme.panelRadius).stroke(Theme.line))
                    }
                }

                if !section.routes.isEmpty {
                    DetailSection("Forwarding") {
                        CodeBlock(lines: section.routes)
                    }
                }
                if let notice = section.notice { Caption(notice) }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// One task: its state and actions, the whole command (wrapped, never cut), and where its output goes.
struct TaskRowView: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskRow

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                StatusDot(state: task.health.dot).frame(width: 14, height: 14)
                Text(verbatim: task.name).fontWeight(.semibold)
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    // A crashed task can be both started and stopped; what it wants is one clear way back.
                    if task.health == .broken && task.canStop {
                        Button("Restart Now") { Task { await model.restartTask(site: task.site, task: task.name) } }
                        Button("Stop") { Task { await model.stopTask(site: task.site, task: task.name) } }
                    } else {
                        if task.canStart {
                            Button("Start") { Task { await model.startTask(site: task.site, task: task.name) } }
                        }
                        if task.canStop {
                            Button("Stop") { Task { await model.stopTask(site: task.site, task: task.name) } }
                            Button("Restart") { Task { await model.restartTask(site: task.site, task: task.name) } }
                        }
                    }
                    // Nothing has run (or been logged) before the file is approved.
                    if task.canStart || task.canStop {
                        Button("Open Log") { model.openTaskLog(site: task.site, task: task.name) }
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(isBusy)
            }
            // The state has its own line: a crash says why, and that takes room.
            Text(verbatim: task.stateText)
                .foregroundStyle(task.health == .broken ? Theme.badText : Theme.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            CodeBlock(lines: [task.command])
            HStack(spacing: 14) {
                Label(task.restartsOnChange ? "Restarts when code changes" : "Keeps running until stopped",
                      systemImage: task.restartsOnChange ? "arrow.triangle.2.circlepath" : "infinity")
                Label(task.logPath, systemImage: "doc.text")
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .font(.caption)
            .foregroundStyle(Theme.inkMuted)
            if let warning = task.warning { Caption(warning) }
        }
        .padding(12)
    }

    private var isBusy: Bool {
        [Request.taskStart(site: task.site, task: task.name), .taskStop(site: task.site, task: task.name),
         .taskRestart(site: task.site, task: task.name)].contains(where: model.isBusy)
    }
}

/// Every command and forwarding line the site's `paddock.json` would run, exactly as the daemon reported them, in
/// full; or why there is nothing to approve. `Approve` approves exactly what is shown; it is never the default
/// button.
struct ApprovalSheet: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: "Approve the tasks of \(model.approvalSite ?? "")?")
                .font(.headline)
            switch model.approvalState {
            case .loading:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Reading paddock.json…")
                }
            case .ready(let shown):
                Text(verbatim: shown.heading)
                    .fixedSize(horizontal: false, vertical: true)
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(shown.lines.enumerated()), id: \.offset) { _, line in
                            Text(verbatim: line)
                                .font(.system(.body, design: .monospaced))
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .textSelection(.enabled)
                    .padding(10)
                }
                .frame(minHeight: 120, maxHeight: 360)
                .tableSurface()
                Caption(shown.isChange
                        ? "The approved version keeps running until you approve this one."
                        : "Paddock runs these commands in the site's folder whenever it runs, until you turn them off.")
            case .nothingToApprove(let reason), .failed(let reason):
                Text(verbatim: reason)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let error = model.approvalError { VerbatimErrorText(text: error) }
            HStack {
                Spacer()
                switch model.approvalState {
                case .loading, .ready:
                    Button("Not Now") { model.dismissApproval() }
                        .keyboardShortcut(.cancelAction)
                    // No default-action shortcut: Return must not approve.
                    Button("Approve") {
                        if let site = model.approvalSite { Task { await model.approveTasks(site: site) } }
                    }
                    .disabled(!model.canApprove || approving)
                case .nothingToApprove, .failed:
                    Button("Close") { model.dismissApproval() }
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
        .padding(20)
        .frame(width: 560)
        .foregroundStyle(Theme.ink)
        .tint(Theme.accentText)
        .background(Theme.ground)
    }

    /// An approval of what is shown is in flight.
    private var approving: Bool {
        guard let shown = model.shownApproval else { return false }
        return model.isBusy(shown.approveRequest)
    }
}
