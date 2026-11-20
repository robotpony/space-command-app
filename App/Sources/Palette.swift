import AppKit
import SwiftUI

/// The app's palette as tokens, each with a dark and a light value
/// (docs/design/README.md, Palette and Colour roles). Accents carry meaning,
/// never decoration. Settings takes its surfaces and words from these too,
/// while its controls stay the system's (docs/design/settings.md › Window
/// colours).
enum Palette {
    // Surfaces and text
    static let base = tone(dark: 0x292520, light: 0xf6f1ea)
    static let surface = tone(dark: 0x322d27, light: 0xfffdf9)
    static let overlay = tone(dark: 0x3c3731, light: 0xebe3d8)
    /// The top card under focus: its own background (docs/design/README.md).
    static let raised = tone(dark: 0x3d362e, light: 0xfff7ea)
    static let text = tone(dark: 0xe5c7a9, light: 0x2f2a24)
    /// Under Increase Contrast, Dim takes Text's values and Faint takes
    /// Dim's (Phase 20, the user, 2026-11-19).
    static let dim = tone(dark: 0xa8927c, light: 0x7a6b5c, contrast: (dark: 0xe5c7a9, light: 0x2f2a24))
    /// At least 3:1 on every surface (the user, 2026-11-19; it was 0x6f6255
    /// and 0xb3a594, about 2:1).
    static let faint = tone(dark: 0x907e6c, light: 0x8c8173, contrast: (dark: 0xa8927c, light: 0x7a6b5c))
    /// Hairline borders on cards and dividers.
    static let edge = tone(dark: 0xffebd2, light: 0x3c2814, darkAlpha: 0.07, lightAlpha: 0.09)
    static let raisedEdge = tone(dark: 0xffebd2, light: 0xa06e28, darkAlpha: 0.13, lightAlpha: 0.22)

    // Roles
    /// `#p0`, errors, refused writes.
    static let terracotta = tone(dark: 0xff645a, light: 0xd63a31)
    /// `#p1`.
    static let clay = tone(dark: 0xd0633d, light: 0xb04e2b)
    /// `#p2`, stale projects, doc drift.
    static let amber = tone(dark: 0xf5ae2e, light: 0xb57609)
    /// Done, progress, healthy.
    static let moss = tone(dark: 0x85c54c, light: 0x5c9a2a)
    /// Quiet "ok" states, published posts.
    static let oak = tone(dark: 0x509552, light: 0x3d7a3f)
    /// The mark, `#idea`, suggestions and inferences, focus rings.
    static let sage = tone(dark: 0x1398b9, light: 0x0d7895)
    /// `#focus` only, once per screen.
    static let leaf = tone(dark: 0x98e036, light: 0x5f9a12)

    /// The teaser site's stripe across the top of About: decoration, not a
    /// role. Always the bright tones; in light mode, mixed 85% with Base.
    static let stripe = (moss: bright(0x85c54c), amber: bright(0xf5ae2e), clay: bright(0xd0633d),
                         terracotta: bright(0xff645a), sage: bright(0x1398b9))

    /// The same token for AppKit, where SwiftUI's `Color` doesn't reach
    /// (window backgrounds, the menu bar dot).
    static func ns(_ color: Color) -> NSColor { NSColor(color) }

    /// Increase Contrast, read from the appearance or the system setting;
    /// `--increase-contrast` (Debug) stands in for it, for `--snapshot`.
    nonisolated(unsafe) static var forcesContrast = false

    private static func tone(dark: UInt32, light: UInt32, darkAlpha: CGFloat = 1, lightAlpha: CGFloat = 1,
                             contrast: (dark: UInt32, light: UInt32)? = nil) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.accessibilityHighContrastDarkAqua, .accessibilityHighContrastAqua,
                                                    .darkAqua, .aqua])
            let isDark = match == .darkAqua || match == .accessibilityHighContrastDarkAqua
            let high = forcesContrast || match == .accessibilityHighContrastAqua
                || match == .accessibilityHighContrastDarkAqua
                || NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
            if high, let contrast { return rgb(isDark ? contrast.dark : contrast.light, 1) }
            return isDark ? rgb(dark, darkAlpha) : rgb(light, lightAlpha)
        })
    }

    private static func bright(_ hex: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let tone = rgb(hex, 1)
            guard appearance.bestMatch(from: [.darkAqua, .aqua]) == .aqua else { return tone }
            return tone.blended(withFraction: 0.15, of: rgb(0xf6f1ea, 1)) ?? tone
        })
    }

    private static func rgb(_ hex: UInt32, _ alpha: CGFloat) -> NSColor {
        NSColor(srgbRed: CGFloat(hex >> 16 & 0xff) / 255, green: CGFloat(hex >> 8 & 0xff) / 255,
                blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
    }
}

/// Type: SF Pro Rounded for the UI, SF Mono for file names (docs/design/README.md,
/// Type). Both are system fonts, so nothing is bundled.
enum Typeface {
    // The panel's five steps (docs/design/README.md, One type scale). Use
    // these, not sizes, so they can't drift. About keeps its own.

    /// The header's scope title.
    static func title() -> Font { ui(16, weight: .semibold) }
    /// Every row's main text: tasks, ideas, posts, board names, copies.
    static func body(_ weight: Font.Weight = .regular) -> Font { ui(bodySize, weight: weight) }
    /// Sentences under a row: a draft's note, an intro, a refusal.
    static func prose(_ weight: Font.Weight = .regular) -> Font { ui(12, weight: weight) }
    /// Chips, text buttons and section labels.
    static func control(_ weight: Font.Weight = .medium) -> Font { ui(controlSize, weight: weight) }
    /// Ages, dates, file names and kinds.
    static func meta(_ weight: Font.Weight = .regular) -> Font { ui(11, weight: weight) }
    /// SF Mono, one step under the text beside it: 12 by body, 11 by meta.
    static func code(byMeta: Bool = false, weight: Font.Weight = .regular) -> Font { mono(byMeta ? 11 : 12, weight: weight) }

    /// Sizes from the 13 pt design; `ui` and `mono` scale them.
    static let bodySize: CGFloat = 13
    static let controlSize: CGFloat = 12

    /// A size from the 13 pt design at the system's text size, as Settings
    /// scales (`SettingsType.base`, which `--text-size` stands in for): the
    /// panel's type, and the heights that hold a line of it. Exact at 13.
    static func scaled(_ points: CGFloat) -> CGFloat {
        SettingsType.base == 13 ? points : points * SettingsType.base / 13
    }

    static func ui(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: scaled(size), weight: weight, design: .rounded)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: scaled(size), weight: weight, design: .monospaced)
    }

    /// `body()` and `code()`, for text drawn in AppKit.
    static func nsBody() -> NSFont {
        let plain = NSFont.systemFont(ofSize: scaled(bodySize))
        return plain.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: scaled(bodySize)) } ?? plain
    }

    static func nsCode() -> NSFont {
        .monospacedSystemFont(ofSize: scaled(12), weight: .regular)
    }
}

/// The ␣⌘ mark as the app icon draws it, for About and the panel header's
/// badge: Paper in light mode and Charcoal in dark, copies of the site's
/// `mark-light.svg` and `mark-dark.svg`.
enum AppMark {
    static let light = load("IconMark-light")
    static let dark = load("IconMark-dark")

    private static func load(_ name: String) -> NSImage {
        guard let url = Bundle.main.url(forResource: name, withExtension: "svg"),
              let image = NSImage(contentsOf: url) else { return NSImage() }
        return image
    }
}

/// The app icon's mark in the app's appearance.
struct AppMarkImage: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Image(nsImage: colorScheme == .dark ? AppMark.dark : AppMark.light)
            .resizable()
    }
}

/// The app's motion in one place (docs/design/motion.md): the system's
/// snappy spring for opening, moving and morphing, short fades, and under
/// Reduce Motion no movement at all, the layout
/// changing in place while what appears fades in, as search does (95).
@MainActor
enum Motion {
    /// Reduce Motion: movement goes, fades stay.
    static var reduced: Bool { Preferences.shared.reducesMotion }

    static var open: Animation? { reduced ? nil : .snappy(duration: 0.2) }

    /// Rows closing a gap or making room: the list's default move, or none.
    static var move: Animation? { reduced ? nil : .snappy(duration: 0.25) }

    /// A fade in or out, kept under Reduce Motion: fading isn't movement.
    static let fade = Animation.easeOut(duration: 0.2)

    /// One shape becoming another (an idea's ring into a task's box), or
    /// an instant change.
    static var morph: Animation? { reduced ? nil : .snappy(duration: 0.3) }

    /// What an opened row or card shows: a fade, which carries its own
    /// timing when `open` has none.
    static var reveal: AnyTransition {
        reduced ? .opacity.animation(.easeOut(duration: 0.2)) : .opacity
    }
}
