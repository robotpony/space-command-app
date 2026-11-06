import SwiftUI
import SpaceCommandIndex

/// The panel at launch with folders granted and no index yet (a first
/// launch after granting, or after Rebuild Index): the wait, named (A in
/// `docs/design/mocks/launch-wait.html`, T197). Nothing for the first
/// half second, so a quick launch never flashes; then "Reading N
/// folders…" and a thin bar; after 3 s, the folder it's on.
struct LaunchWait: View {
    let library: Library
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static func reading(_ count: Int) -> String {
        count == 1 ? "Reading 1 folder…" : "Reading \(count) folders…"
    }

    var body: some View {
        TimelineView(.periodic(from: library.launchedAt, by: 0.25)) { context in
            let elapsed = context.date.timeIntervalSince(library.launchedAt)
            VStack(alignment: .leading, spacing: 8) {
                if elapsed >= 0.5 {
                    Text(Self.reading(library.granted))
                        .font(Typeface.prose())
                        .foregroundStyle(Palette.faint)
                    WaitBar(moving: !reduceMotion)
                    if elapsed >= 3, let folder = library.opening {
                        Text("\(folder.name) · \(folder.number) of \(folder.of)")
                            .font(Typeface.meta())
                            .monospacedDigit()
                            .foregroundStyle(Palette.faint)
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A 2 pt track with a short bar sliding along it while the read runs;
/// under Reduce Motion, the track filled faintly instead.
private struct WaitBar: View {
    let moving: Bool
    @State private var phase: CGFloat = 0

    var body: some View {
        Capsule()
            .fill(Palette.edge)
            .frame(width: 160, height: 2)
            .overlay(alignment: .leading) {
                if moving {
                    Capsule()
                        .fill(Palette.dim)
                        .frame(width: 64, height: 2)
                        .offset(x: -64 + phase * (160 + 64))
                        .onAppear {
                            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: false)) { phase = 1 }
                        }
                } else {
                    Capsule().fill(Palette.dim.opacity(0.5))
                }
            }
            .clipShape(Capsule())
    }
}

/// Last launch's lists are showing while the index catches up (B in
/// `docs/design/mocks/launch-wait.html`): one faint line under the
/// header, which fades once the index is current.
struct CatchingUpLine: View {
    let count: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Palette.dim)
                .frame(width: 6, height: 6)
                .opacity(dim ? 0.3 : 1)
            Text(count == 1 ? "Catching up · 1 folder" : "Catching up · \(count) folders")
                .font(Typeface.meta())
                .monospacedDigit()
                .foregroundStyle(Palette.faint)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: 18, alignment: .leading)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { dim = true }
        }
    }
}
