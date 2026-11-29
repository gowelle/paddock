import AppKit
import PaddockCore
import SwiftUI

struct GeneralTab: View {
    @EnvironmentObject private var model: AppModel
    @SwiftUI.State private var confirmingRestore = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SettingsPanel("At login") {
                        HStack {
                            Text("Start Paddock at login")
                            Spacer()
                            Toggle("Start Paddock at login", isOn: Binding(
                                get: { model.startsAtLogin },
                                set: { on in Task { await model.setStartsAtLogin(on) } }))
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.small)
                                .disabled(!model.systemIntegrationEnabled)
                        }
                        Caption(model.systemIntegrationEnabled ? AppModel.startsAtLoginCaption : AppModel.unavailableCaption)
                    }

                    SettingsPanel("Sites folders") {
                        ForEach(model.parked, id: \.self) { path in
                            HStack {
                                Image(systemName: "folder")
                                    .foregroundStyle(Theme.inkMuted)
                                Text(Self.abbreviated(path))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .textSelection(.enabled)
                                Spacer()
                                Button("Remove") { Task { await model.perform(.forget(path: path)) } }
                                    .controlSize(.small)
                                    .help("Stop serving this folder's sites. The folder itself is not touched.")
                            }
                            Rectangle().fill(Theme.line).frame(height: 1)
                        }
                        HStack(spacing: 12) {
                            Button("Add Folder…", action: addFolder)
                            Caption("Every folder inside one of these is served at its own .test address.")
                        }
                    }

                    if !model.shellConfigured {
                        SettingsPanel("Terminal") {
                            Button("Add Paddock to Terminal") { Task { await model.addToTerminal() } }
                                .disabled(!model.systemIntegrationEnabled)
                            Caption(model.systemIntegrationEnabled
                                    ? "Lets new Terminal windows use php, composer and paddock."
                                    : AppModel.unavailableCaption)
                        }
                    }

                    SettingsPanel("Before Paddock") {
                        Button("Restore Previous Setup…") { confirmingRestore = true }
                            .disabled(!model.systemIntegrationEnabled)
                        if !model.systemIntegrationEnabled {
                            Caption(AppModel.unavailableCaption)
                        } else if let message = model.restoreMessage {
                            Caption(message)
                        } else {
                            Caption("Stops serving sites and puts your .test DNS setting back as it was.")
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            SettingsFooter()
        }
        .alert("Restore your previous setup?", isPresented: $confirmingRestore) {
            Button("Restore", role: .destructive) { Task { await model.restorePreviousSetup() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Paddock will stop serving sites and put your .test DNS setting back.")
        }
    }

    private func addFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Add"
        activateApp()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task { await model.perform(.park(path: url.path)) }
    }

    static func abbreviated(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }
}

/// Small secondary text under a control.
struct Caption: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(Theme.inkMuted)
            .fixedSize(horizontal: false, vertical: true)
    }
}
