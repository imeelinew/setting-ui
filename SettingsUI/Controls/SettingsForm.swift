import AppKit
import SwiftUI

/// Shared spring shared across Liquid Glass controls (segmented picker lens and glass sliders).
let glassSpring = Animation.spring(response: 0.26, dampingFraction: 0.86)

/// Native macOS grouped settings form with rubber-band scroll bounce disabled.
struct PreferencesForm<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        Form {
            content
        }
        .formStyle(.grouped)
        .background(DisableScrollBounce().allowsHitTesting(false))
        .contentMargins(.top, 0, for: .scrollContent)
    }
}

/// Consistent row title with an optional single-line secondary description.
struct SettingsRowTitle: View {
    let title: LocalizedStringKey
    var description: LocalizedStringKey? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2.5) {
            Text(title)
                .font(.system(size: 13))
                .foregroundStyle(.primary)
            if let description {
                Text(description)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Switch row with an optional inline description underneath the label.
struct SettingsToggleRow: View {
    let title: LocalizedStringKey
    var description: LocalizedStringKey? = nil
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            SettingsRowTitle(title: title, description: description)
        }
        .toggleStyle(.switch)
    }
}

/// Standard two-column settings row: title/description on the left, control on the right.
struct PreferencesRow<Content: View>: View {
    let label: LocalizedStringKey
    var description: LocalizedStringKey? = nil
    var alignment: VerticalAlignment = .center
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: alignment, spacing: 14) {
            SettingsRowTitle(title: label, description: description)
            Spacer(minLength: 12)
            content
                .textSelection(.disabled)
        }
    }
}

/// 22x22 vertical-gradient SF Symbol badge used in the sidebar and icon-prefixed toggle rows.
struct SettingsBadgeIcon: View {
    let symbolName: String
    let topColor: Color
    let bottomColor: Color
    var symbolSize: CGFloat = 11

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [topColor, bottomColor],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            Image(systemName: symbolName)
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: 22, height: 22)
        .shadow(color: .black.opacity(0.10), radius: 1, y: 0.5)
    }
}

/// Forces the standard arrow pointer over custom SwiftUI controls containing `Text` labels
/// so AppKit never swaps to an I-beam cursor.
struct ArrowCursorOverlay: NSViewRepresentable {
    func makeNSView(context: Context) -> ArrowCursorView { ArrowCursorView() }
    func updateNSView(_ nsView: ArrowCursorView, context: Context) {}
}

final class ArrowCursorView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .arrow)
    }
}

/// Disables vertical elastic overscroll on the enclosing AppKit `NSScrollView` hosting a SwiftUI `Form`.
struct DisableScrollBounce: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { ScrollBounceMarker() }

    func updateNSView(_ view: NSView, context: Context) {
        (view as? ScrollBounceMarker)?.apply()
    }
}

private final class ScrollBounceMarker: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        apply()
    }

    func apply() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let scrollView = enclosingScrollView {
                scrollView.verticalScrollElasticity = .none
                return
            }
            var ancestor = superview
            while let view = ancestor {
                let scrollViews = Self.scrollViews(in: view)
                if !scrollViews.isEmpty {
                    scrollViews.forEach { $0.verticalScrollElasticity = .none }
                    return
                }
                ancestor = view.superview
            }
        }
    }

    private static func scrollViews(in view: NSView) -> [NSScrollView] {
        if let scrollView = view as? NSScrollView { return [scrollView] }
        return view.subviews.flatMap { scrollViews(in: $0) }
    }
}
