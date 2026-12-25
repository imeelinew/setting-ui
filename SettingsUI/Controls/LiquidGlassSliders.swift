import AppKit
import SwiftUI

/// Straight-track slider whose knob is a native Liquid Glass capsule.
/// Pressing expands the knob into a clear magnifying lens over the track.
private struct GlassTrackSlider: View {
    let position: Double
    var ticks: [Double] = []
    var tickSize: CGSize = CGSize(width: 2, height: 8)
    var onBegin: () -> Void = {}
    let onDrag: (Double) -> Void
    var onEnd: () -> Void = {}

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDragging = false

    private let knobSize = CGSize(width: 24, height: 15)
    private let pressedKnobSize = CGSize(width: 36, height: 26)
    private let trackHeight: CGFloat = 4

    private var expanded: Bool { isDragging && !reduceMotion }
    private var trackInset: CGFloat { knobSize.width / 2 - trackHeight / 2 }

    private func x(for value: Double, width: CGFloat) -> CGFloat {
        knobSize.width / 2 + CGFloat(min(max(value, 0), 1)) * max(1, width - knobSize.width)
    }

    private func trackLayer(size: CGSize) -> some View {
        let dark = colorScheme == .dark
        let clamped = min(max(position, 0), 1)
        let trackWidth = max(trackHeight, size.width - trackInset * 2)
        let fillWidth = clamped <= 0.0005
            ? 0
            : max(trackHeight, x(for: clamped, width: size.width) - trackInset + trackHeight / 2)

        return ZStack(alignment: .leading) {
            Capsule(style: .continuous)
                .fill(Color.primary.opacity(dark ? 0.16 : 0.11))
                .frame(width: trackWidth, height: trackHeight)
                .offset(x: trackInset)
            if fillWidth > 0 {
                Capsule(style: .continuous)
                    .fill(Color.accentColor)
                    .frame(width: min(trackWidth, fillWidth), height: trackHeight)
                    .offset(x: trackInset)
            }
            ForEach(Array(ticks.enumerated()), id: \.offset) { _, tick in
                RoundedRectangle(cornerRadius: 1, style: .continuous)
                    .fill(
                        tick <= clamped + 0.0005
                            ? Color.accentColor
                            : Color.primary.opacity(dark ? 0.34 : 0.24)
                    )
                    .frame(width: tickSize.width, height: tickSize.height)
                    .position(x: x(for: tick, width: size.width), y: size.height / 2)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func knobRect(in size: CGSize) -> CGRect {
        let knob = expanded ? pressedKnobSize : knobSize
        let centerX = x(for: position, width: size.width)
        return CGRect(
            x: centerX - knob.width / 2,
            y: size.height / 2 - knob.height / 2,
            width: knob.width,
            height: knob.height
        )
    }

    private func knob(_ rect: CGRect) -> some View {
        Color.clear
            .frame(width: rect.width, height: rect.height)
            .glassEffect(expanded ? .clear : .regular, in: Capsule(style: .continuous))
            .position(x: rect.midX, y: rect.midY)
            .allowsHitTesting(false)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let rect = knobRect(in: size)
            ZStack {
                trackLayer(size: size)
                knob(rect)
            }
            .animation(reduceMotion ? nil : glassSpring, value: isDragging)
            .animation(reduceMotion || isDragging ? nil : glassSpring, value: position)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        guard isEnabled else { return }
                        if !isDragging {
                            isDragging = true
                            onBegin()
                        }
                        let raw = (gesture.location.x - knobSize.width / 2) / max(1, size.width - knobSize.width)
                        onDrag(Double(min(max(raw, 0), 1)))
                    }
                    .onEnded { _ in
                        guard isDragging else { return }
                        isDragging = false
                        onEnd()
                    }
            )
        }
        .zIndex(isDragging ? 10 : 0)
    }
}

/// Continuous volume slider with a visible center detent (0.5) and magnetic alignment snap.
struct MagneticDetentSlider: View {
    @Binding var value: Double
    var detent: Double = 0.5
    var snapRadius: Double = 0.048
    var onCommit: () -> Void = {}

    @Environment(\.isEnabled) private var isEnabled
    @State private var wasInDetent = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: value <= 0.01 ? "speaker.slash.fill" : "speaker.wave.1.fill")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 14)

            GlassTrackSlider(
                position: value,
                ticks: [detent],
                onBegin: { wasInDetent = abs(value - detent) < 0.001 },
                onDrag: { raw in
                    let inDetent = abs(raw - detent) <= snapRadius
                    if inDetent, !wasInDetent {
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                    }
                    wasInDetent = inDetent
                    let snapped = inDetent ? detent : raw
                    if abs(value - snapped) > 0.0005 {
                        value = snapped
                    }
                },
                onEnd: onCommit
            )
            .frame(width: 160, height: 26)

            Image(systemName: "speaker.wave.3.fill")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 14)
        }
        .opacity(isEnabled ? 1 : 0.45)
        .pointerStyle(.default)
        .overlay(ArrowCursorOverlay().allowsHitTesting(false))
        .accessibilityElement(children: .ignore)
        .accessibilityValue(Text(verbatim: "\(Int((value * 100).rounded()))%"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(1, value + 0.1)
            case .decrement: value = max(0, value - 0.1)
            @unknown default: break
            }
            onCommit()
        }
    }
}

/// Discrete glass slider: the knob tracks the pointer freely, clicks at stops via haptics,
/// and settles on the nearest stop. Selection commits only on release so callers can
/// confirm destructive changes and let the knob spring back on cancel.
struct GlassStepSlider<Option: Hashable>: View {
    let options: [Option]
    let selection: Option
    let title: (Option) -> LocalizedStringKey
    let onCommit: (Option) -> Void

    @Environment(\.isEnabled) private var isEnabled
    @State private var dragPosition: Double?
    @State private var lastStop: Int?

    private var lastIndex: Int { max(1, options.count - 1) }
    private func position(of index: Int) -> Double { Double(index) / Double(lastIndex) }

    private func nearestIndex(to position: Double) -> Int {
        min(options.count - 1, max(0, Int((position * Double(lastIndex)).rounded())))
    }

    private var selectedIndex: Int { options.firstIndex(of: selection) ?? 0 }
    private var position: Double { dragPosition ?? position(of: selectedIndex) }
    private var shownIndex: Int { dragPosition.map(nearestIndex(to:)) ?? selectedIndex }

    var body: some View {
        HStack(spacing: 10) {
            ZStack(alignment: .trailing) {
                ForEach(options, id: \.self) { option in
                    Text(title(option))
                        .font(.system(size: 12.5).monospacedDigit())
                        .lineLimit(1)
                        .hidden()
                }
                Text(title(options[shownIndex]))
                    .font(.system(size: 12.5).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            GlassTrackSlider(
                position: position,
                ticks: options.indices.map(position(of:)),
                tickSize: CGSize(width: 1.5, height: 7),
                onBegin: { lastStop = selectedIndex },
                onDrag: { raw in
                    dragPosition = raw
                    let stop = nearestIndex(to: raw)
                    if stop != lastStop {
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        lastStop = stop
                    }
                },
                onEnd: {
                    let target = options[nearestIndex(to: dragPosition ?? position)]
                    dragPosition = nil
                    if target != selection { onCommit(target) }
                }
            )
            .frame(width: 172, height: 26)
        }
        .opacity(isEnabled ? 1 : 0.45)
        .pointerStyle(.default)
        .overlay(ArrowCursorOverlay().allowsHitTesting(false))
        .accessibilityElement(children: .ignore)
        .accessibilityValue(Text(title(options[shownIndex])))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment where selectedIndex < options.count - 1:
                onCommit(options[selectedIndex + 1])
            case .decrement where selectedIndex > 0:
                onCommit(options[selectedIndex - 1])
            default:
                break
            }
        }
    }
}
