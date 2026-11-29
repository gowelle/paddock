import PaddockCore
import SwiftUI

/// The size the old Settings window had; the snapshot tool still renders a tab alone at it.
enum SettingsView {
    static let size = CGSize(width: 540, height: 420)
}

extension View {
    /// The design system's ground, ink and accent for a settings tab, in the window or a snapshot.
    func settingsTheme() -> some View {
        foregroundStyle(Theme.ink)
            .tint(Theme.accentText)
            .background(Theme.ground)
    }
}

extension View {
    /// A table drawn on the design system's surface, with a hairline edge, instead of the system's white.
    func tableSurface() -> some View {
        plainRows()
            .scrollContentBackground(.hidden)
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.panelRadius))
            .overlay(RoundedRectangle(cornerRadius: Theme.panelRadius).stroke(Theme.line))
    }
}

extension View {
    /// Without the system's alternating row stripes, which are white in the light appearance and would sit on
    /// the theme's surface as bars. (The system offers this from macOS 14; on 13 the stripes stay.)
    @ViewBuilder
    func plainRows() -> some View {
        if #available(macOS 14, *) {
            alternatingRowBackgrounds(.disabled)
        } else {
            self
        }
    }
}

/// Small secondary text under a table. Not `Caption`: a text that fixes its own height, beside a table, makes
/// the tab taller than its window and pushes the table's top out of view. This one takes the room it is given.
struct TableCaption: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(Theme.inkMuted)
            .lineLimit(3)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The error line at the foot of a settings tab.
struct SettingsFooter: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if let error = model.lastError {
            ErrorLine(text: error)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
        }
    }
}

/// The top of every area of the main window: its name, one line about what is in it, and its own
/// controls at the trailing edge. One shape everywhere, so the window reads as one thing.
struct AreaHeader<Trailing: View>: View {
    let title: String
    var summary: String?
    @ViewBuilder var trailing: () -> Trailing

    init(_ title: String, summary: String? = nil, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.summary = summary
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title).font(Theme.heading(22))
            if let summary {
                Text(summary).foregroundStyle(Theme.inkMuted).lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 12)
            trailing()
        }
        // The same height with or without a control at the trailing edge, so the content below never shifts
        // from one area to the next.
        .frame(height: 30)
    }
}

extension AreaHeader where Trailing == EmptyView {
    init(_ title: String, summary: String? = nil) {
        self.init(title, summary: summary) { EmptyView() }
    }
}
