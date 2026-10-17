import AppKit
import SwiftUI

/// The glance from the menu bar: focus, the next few items by priority, and
/// one "needs a look" health row. Only the shell for now; its content
/// arrives with Focus (PLAN.md, Phase 9).
@MainActor
final class TrayPopover: NSObject, NSPopoverDelegate {
    private let popover = NSPopover()

    /// `menu` makes the app's menu, for the ⋮ button; `showAbout` is for
    /// the mark.
    init(menu: @escaping () -> NSMenu, showAbout: @escaping () -> Void) {
        super.init()
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        let host = NSHostingController(rootView: WithPreferences { TrayView(menu: menu, showAbout: showAbout) })
        // The popover takes its size from the view before it's placed.
        // Otherwise it's placed at a default size and then shrinks, which
        // keeps its bottom edge and leaves it hanging far below the icon.
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
    }

    var isShown: Bool { popover.isShown }

    func close() {
        if popover.isShown { popover.performClose(nil) }
    }

    func toggle(from button: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }
}

struct TrayView: View {
    let menu: () -> NSMenu
    let showAbout: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // A slim header like the panel's: the mark (About), the title,
            // and the ⋮ for the app's menu. The title is fixed, since the
            // tray has no scope menu: its glance is closest to Today.
            HStack(spacing: 8) {
                MarkButton(action: showAbout)
                Text("Today")
                    .font(Typeface.ui(16, weight: .semibold))
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                    .padding(.horizontal, 4)
                Spacer(minLength: 8)
                MoreButton(menu: menu)
            }
            Text("Nothing in focus")
                .font(Typeface.ui(12))
                .foregroundStyle(Palette.faint)
        }
        .padding(12)
        .frame(width: 300, alignment: .leading)
        // Solid charcoal, not Liquid Glass (design/README.md).
        .background(Palette.base)
    }
}
