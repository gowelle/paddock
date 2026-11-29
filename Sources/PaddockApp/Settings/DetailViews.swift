import AppKit
import PaddockCore
import SwiftUI

// The pieces Services and Tasks share: a list of things on the left, everything about the chosen one on the
// right. Plain; the model holds the logic.

extension OverviewItem.State {
    /// The dot that stands for this state everywhere in the window.
    var dot: StatusDot.State {
        switch self {
        case .running: return .running
        case .broken: return .blocked
        case .stopped: return .stopped
        }
    }
}

/// One row of a list beside a detail pane: its state, its name, one line about it, and a short fact at the
/// trailing edge. The chosen row is filled with the accent, as a selected row is anywhere on the Mac.
struct MasterRow: View {
    let state: OverviewItem.State
    let title: String
    var detail: String?
    var trailing: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                StatusDot(state: state.dot).frame(width: 14, height: 14)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: title).fontWeight(.medium).lineLimit(1)
                    if let detail {
                        Text(verbatim: detail)
                            .font(.caption)
                            .foregroundStyle(detailColour)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 6)
                if let trailing {
                    Text(verbatim: trailing)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(isSelected ? Theme.onAccent : Theme.inkMuted)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(isSelected ? Theme.onAccent : Theme.ink)
            .background(RoundedRectangle(cornerRadius: 5).fill(isSelected ? Theme.accent : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var detailColour: Color {
        if isSelected { return Theme.onAccent }
        return state == .broken ? Theme.badText : Theme.inkMuted
    }
}

/// A titled group in a detail pane.
struct DetailSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.inkMuted)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A name and its value on one line, the names in a column.
struct DetailField<Value: View>: View {
    let name: String
    @ViewBuilder var value: () -> Value

    init(_ name: String, @ViewBuilder value: @escaping () -> Value) {
        self.name = name
        self.value = value
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(name)
                .foregroundStyle(Theme.inkMuted)
                .frame(width: 130, alignment: .leading)
            value()
            Spacer(minLength: 0)
        }
    }
}

/// Lines of text to read and copy exactly: a command, `.env` lines, a forwarding rule.
struct CodeBlock: View {
    let lines: [String]

    var body: some View {
        Text(verbatim: lines.joined(separator: "\n"))
            .font(.system(size: 12, design: .monospaced))
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(RoundedRectangle(cornerRadius: Theme.panelRadius).fill(Theme.ground))
            .overlay(RoundedRectangle(cornerRadius: Theme.panelRadius).stroke(Theme.line))
    }
}

/// A small button that puts text on the clipboard.
struct CopyButton: View {
    let text: String
    let help: String

    var body: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        } label: {
            Image(systemName: "doc.on.doc")
        }
        .buttonStyle(.borderless)
        .help(help)
        .accessibilityLabel(Text(help))
    }
}

/// The left column of a list-and-detail area, at the width every such area uses.
struct MasterColumn<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) { content() }
                .padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 270)
        .tableSurface()
    }
}

/// What an area shows when it has nothing to show yet: one centred line saying why, and the button that fixes it.
struct EmptyArea: View {
    let message: String
    var buttonTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 12) {
            Text(verbatim: message)
                .foregroundStyle(Theme.inkMuted)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
                .frame(maxWidth: 420)
            if let buttonTitle, let action {
                Button(buttonTitle, action: action)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.ground)
    }
}

/// A titled white panel of settings, ruled in hairlines like every table in the window.
struct SettingsPanel<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.inkMuted)
            VStack(alignment: .leading, spacing: 8) { content() }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: Theme.panelRadius).fill(Theme.surface))
                .overlay(RoundedRectangle(cornerRadius: Theme.panelRadius).stroke(Theme.line))
        }
    }
}
