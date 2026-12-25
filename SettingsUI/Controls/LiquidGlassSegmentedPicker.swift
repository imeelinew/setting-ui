import AppKit
import SwiftUI

/// Shared Liquid Glass capsule shell: surface tint, top/bottom specular sheen, soft inner
/// highlight rim, outer hairline gradient, and resting/pressed elevation shadow.
private struct LiquidGlassCapsule<Content: View>: View {
    let rect: CGRect
    let pressed: Bool
    let expanded: Bool
    @ViewBuilder var content: Content

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        let shape = Capsule(style: .continuous)
        let surface = Color(white: dark ? (expanded ? 0.19 : 0.29) : (expanded ? 0.955 : 0.985))
        let rim = dark ? Color.white : Color.black

        ZStack {
            surface
            content
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(dark ? 0.18 : 0.85), location: 0),
                    .init(color: .clear, location: 0.29),
                    .init(color: .black.opacity(dark ? 0.05 : 0.025), location: 0.53),
                    .init(color: .clear, location: 0.74),
                    .init(color: .white.opacity(dark ? 0.10 : 0.72), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            shape.stroke(.white.opacity(dark ? 0.16 : 0.68), lineWidth: expanded ? 5 : 2)
                .blur(radius: expanded ? 2 : 0.75)
        }
        .frame(width: rect.width, height: rect.height)
        .clipShape(shape)
        .overlay {
            shape.stroke(
                LinearGradient(
                    colors: [rim.opacity(0.30), rim.opacity(0.15), rim.opacity(0.28)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: expanded ? 0.75 : 0.5
            )
        }
        .background {
            shape.fill(surface)
                .shadow(
                    color: .black.opacity(dark ? 0.22 : 0.09),
                    radius: pressed ? 4 : 1.5,
                    y: pressed ? 2 : 1
                )
        }
        .position(x: rect.midX, y: rect.midY)
    }
}

/// Draggable Liquid Glass segmented control with adaptive segment width morphing,
/// dual-masked lens magnification on press/drag, and alignment haptics across stops.
struct LiquidGlassSegmentedPicker<Option: Hashable & Identifiable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> Text

    @Namespace private var trackID
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var drag: DragGesture.Value?
    @State private var segmentFrames: [Option: CGRect] = [:]
    @State private var lastHapticOption: Option?

    private let pressedWidthScale: CGFloat = 1.21
    private let pressedHeight: CGFloat = 39
    private let zoom: CGFloat = 1.095

    init(
        options: [Option],
        selection: Binding<Option>,
        @ViewBuilder label: @escaping (Option) -> Text
    ) {
        self.options = options
        self._selection = selection
        self.label = label
    }

    init(
        options: [Option],
        selection: Binding<Option>,
        labelKey: @escaping (Option) -> LocalizedStringKey
    ) {
        self.options = options
        self._selection = selection
        self.label = { Text(labelKey($0)) }
    }

    private func labels(measure: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(options) { option in
                label(option)
                    .font(.system(size: 13))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 13)
                    .frame(height: 25)
                    .background {
                        if measure {
                            GeometryReader { proxy in
                                Color.clear.preference(
                                    key: SegmentFrameKey<Option>.self,
                                    value: [option: proxy.frame(in: .named(trackID))]
                                )
                            }
                        }
                    }
                    .accessibilityAddTraits(selection == option ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { if isEnabled { selection = option } }
            }
        }
        .padding(1.5)
        .fixedSize()
    }

    private var track: Color {
        Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.085)
    }

    private var isPressed: Bool { drag != nil && isEnabled }
    private var isExpanded: Bool { isPressed && !reduceMotion }

    private func option(at x: CGFloat) -> Option? {
        options.first { option in
            guard let frame = segmentFrames[option] else { return false }
            return frame.minX <= x && x <= frame.maxX
        } ?? options.min {
            abs((segmentFrames[$0]?.midX ?? 0) - x) < abs((segmentFrames[$1]?.midX ?? 0) - x)
        }
    }

    /// Strictly monotonic pointer-to-center map: starts at the grabbed segment's center (zero jump
    /// on press), reaches each neighboring segment's center as the pointer arrives there, and
    /// tracks 1:1 beyond. Avoids lag when adjacent segment widths differ.
    private func center(for drag: DragGesture.Value) -> CGFloat {
        let ordered = segmentFrames.values.sorted { $0.midX < $1.midX }
        guard let first = ordered.first, let last = ordered.last else { return drag.location.x }
        let startX = drag.startLocation.x
        let currentX = drag.location.x
        let startIndex = ordered.firstIndex { $0.minX <= startX && startX <= $0.maxX }
            ?? ordered.indices.min { abs(ordered[$0].midX - startX) < abs(ordered[$1].midX - startX) }
            ?? 0
        let origin = ordered[startIndex].midX

        if currentX > startX {
            guard startIndex + 1 < ordered.count else { return last.midX }
            let nextCenter = ordered[startIndex + 1].midX
            guard currentX < nextCenter else { return min(last.midX, currentX) }
            let span = max(1, nextCenter - startX)
            return origin + ((currentX - startX) / span) * (nextCenter - origin)
        } else if currentX < startX {
            guard startIndex > 0 else { return first.midX }
            let prevCenter = ordered[startIndex - 1].midX
            guard currentX > prevCenter else { return max(first.midX, currentX) }
            let span = max(1, startX - prevCenter)
            return origin - ((startX - currentX) / span) * (origin - prevCenter)
        }
        return origin
    }

    /// Blends the lens width smoothly between neighboring segments as it travels.
    private func width(atCenter x: CGFloat) -> CGFloat {
        let frames = segmentFrames.values.sorted { $0.midX < $1.midX }
        guard let first = frames.first, let last = frames.last else { return 0 }
        if x <= first.midX { return first.width }
        for (a, b) in zip(frames, frames.dropFirst()) where x <= b.midX {
            let t = (x - a.midX) / max(1, b.midX - a.midX)
            return a.width + (b.width - a.width) * t
        }
        return last.width
    }

    private func lensRect(in size: CGSize) -> CGRect? {
        guard let frame = segmentFrames[selection] else { return nil }
        let centerX: CGFloat
        let baseWidth: CGFloat
        if isPressed, let drag {
            centerX = center(for: drag)
            baseWidth = width(atCenter: centerX)
        } else {
            centerX = frame.midX
            baseWidth = frame.width
        }
        let width = baseWidth * (isExpanded ? pressedWidthScale : 1)
        let height = isExpanded ? pressedHeight : frame.height
        return CGRect(x: centerX - width / 2, y: size.height / 2 - height / 2, width: width, height: height)
    }

    private func lens(_ rect: CGRect, size: CGSize) -> some View {
        let dark = colorScheme == .dark
        let expanded = isExpanded
        let shape = Capsule(style: .continuous)
        let offset = size.width / 2 - rect.midX

        return LiquidGlassCapsule(rect: rect, pressed: isPressed, expanded: expanded) {
            shape.fill(Color.primary.opacity(dark ? 0.12 : 0.085))
                .frame(width: size.width - 3, height: size.height - 5)
                .offset(x: offset)
                .opacity(expanded ? 1 : 0)

            // Ease magnification back toward 1x at the rim to avoid clipping glyphs between segments.
            labels(measure: false)
                .offset(x: offset)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .mask {
                    shape.stroke(.white, lineWidth: expanded ? 8 : 0)
                        .blur(radius: 1.5)
                }

            // Zoom around the lens center after aligning the track.
            labels(measure: false)
                .offset(x: offset)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .geometryGroup()
                .scaleEffect(expanded ? zoom : 1)
                .mask {
                    shape.inset(by: expanded ? 4 : 0).fill(.white)
                        .blur(radius: expanded ? 1.5 : 0)
                }
        }
    }

    var body: some View {
        labels(measure: true)
            .background(Capsule(style: .continuous).fill(track))
            .coordinateSpace(name: trackID)
            .onPreferenceChange(SegmentFrameKey<Option>.self) { segmentFrames = $0 }
            .overlay {
                GeometryReader { proxy in
                    if let rect = lensRect(in: proxy.size) {
                        lens(rect, size: proxy.size)
                            .animation(reduceMotion ? nil : glassSpring, value: isPressed)
                            .animation(reduceMotion ? nil : glassSpring, value: selection)
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .contentShape(Capsule())
            .textSelection(.disabled)
            .pointerStyle(.default)
            .overlay(ArrowCursorOverlay().allowsHitTesting(false))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($drag) { value, state, _ in
                        if isEnabled { state = value }
                    }
                    .onChanged { value in
                        guard isEnabled, let target = option(at: center(for: value)) else { return }
                        if let previous = lastHapticOption, target != previous {
                            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        }
                        lastHapticOption = target
                    }
                    .onEnded { value in
                        lastHapticOption = nil
                        guard isEnabled, let target = option(at: center(for: value)),
                              target != selection else { return }
                        selection = target
                    }
            )
            .opacity(isEnabled ? 1 : 0.5)
            .zIndex(isPressed ? 10 : 0)
    }
}

private struct SegmentFrameKey<Option: Hashable>: PreferenceKey {
    static var defaultValue: [Option: CGRect] { [:] }
    static func reduce(value: inout [Option: CGRect], nextValue: () -> [Option: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}
