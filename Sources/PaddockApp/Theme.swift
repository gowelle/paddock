import AppKit
import CoreText
import PaddockCore
import SwiftUI

/// Paddock's colours (the Graphite system, see DESIGN.md): each follows the light or dark appearance.
enum Theme {
    /// Window content background: a cool pale grey.
    static let ground = dynamic(light: 0xECEEF2, dark: 0x1E2126)
    /// Tables, text wells and the menu: white in light, a lifted graphite in dark.
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x2A2E35)
    /// The source list: a bluer grey than the ground, so the two read as separate planes.
    static let sidebar = dynamic(light: 0xDDE2E9, dark: 0x24282E)
    /// Hairlines between rows and round panels.
    static let line = dynamic(light: 0xC6CCD5, dark: 0x3D434C)
    /// Control edges and the stopped status ring.
    static let lineStrong = dynamic(light: 0x8D95A2, dark: 0x7C8593)
    /// Primary text.
    static let ink = dynamic(light: 0x1F2329, dark: 0xE8EBF0)
    /// Captions, details and the quiet error line.
    static let inkMuted = dynamic(light: 0x5F6876, dark: 0xA3ACB9)
    /// Selection and the primary fill: the one blue.
    static let accent = dynamic(light: 0x2F6FD0, dark: 0x3F7FE0)
    /// Text on accent fills and on status lozenges.
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF)
    /// The blue as text: links and tinted controls.
    static let accentText = dynamic(light: 0x1F4FA3, dark: 0x8AB6FF)
    /// Running, secured, checked. Dark enough to carry white lozenge text.
    static let ok = dynamic(light: 0x2E8540, dark: 0x2E8540)
    /// The halo round the running dot.
    static let okTint = dynamic(light: 0xCFE6D4, dark: 0x1E3B26)
    /// Crashed, blocked, needs attention.
    static let bad = dynamic(light: 0xC9372C, dark: 0xD0463B)
    /// Stopped by choice: the grey lozenge.
    static let idle = dynamic(light: 0x6B7480, dark: 0x5F6876)

    // MARK: - Type

    /// The brand's headline face. Only headings use it; menus, tables, body text and controls keep the system font.
    static let headingFamily = "Bricolage Grotesque"
    private static let headingFile = "fonts/BricolageGrotesque.ttf"

    /// Makes the headline face available to this app alone (nothing is installed on the Mac). Call once, before
    /// any view is made. In the app it is in the bundle's resources; run from a build folder, in the repository's.
    @discardableResult
    static func registerFonts() -> Bool {
        let candidates = [
            Bundled.resources.appendingPathComponent(headingFile),
            Bundled.resources.deletingLastPathComponent().appendingPathComponent("Resources").appendingPathComponent(headingFile),
        ]
        guard let file = candidates.first(where: { FileManager.default.fileExists(atPath: $0.path) }) else { return false }
        return CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
    }

    /// A heading. Graphite has no display face: headings are the system font, bold, at the size asked for.
    static func heading(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold)
    }

    private static func dynamic(light: Int, dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(rgb: isDark ? dark : light)
        })
    }
}

private extension NSColor {
    convenience init(rgb: Int) {
        self.init(srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255,
                  green: CGFloat((rgb >> 8) & 0xFF) / 255,
                  blue: CGFloat(rgb & 0xFF) / 255,
                  alpha: 1)
    }
}

/// The dot in front of the status line: running, blocked and stopped differ in shape as well as colour.
struct StatusDot: View {
    enum State { case running, blocked, stopped }
    let state: State

    var body: some View {
        switch state {
        case .running:
            Circle().fill(Theme.ok)
                .frame(width: 8, height: 8)
                .background(Circle().fill(Theme.okTint).frame(width: 14, height: 14))
        case .blocked:
            // A square, so blocked differs from running in shape as well as colour.
            RoundedRectangle(cornerRadius: 1.5).fill(Theme.bad)
                .frame(width: 8, height: 8)
        case .stopped:
            Circle().strokeBorder(Theme.lineStrong, lineWidth: 2)
                .frame(width: 8, height: 8)
        }
    }
}
