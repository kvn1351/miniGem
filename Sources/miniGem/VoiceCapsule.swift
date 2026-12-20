import SwiftUI
import QuartzCore

final class GeminiWindow: NSWindow {
    var onEscape: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 53, let onEscape {
            onEscape()
        } else {
            super.sendEvent(event)
        }
    }
}

struct VoiceCapsule: View {
    static let size = NSSize(width: 244, height: 72)

    let startedAt: Date?
    let stop: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Capsule().fill(Color(white: 0.105).opacity(0.97))
            VoiceGlow(active: startedAt != nil && !reduceMotion)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            HStack(spacing: 0) {
                Image(systemName: "mic")
                    .font(.system(size: 24, weight: .medium))
                    .frame(width: 42)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
                if let startedAt {
                    TimelineView(.periodic(from: startedAt, by: 1)) { context in
                        let seconds = max(0, Int(context.date.timeIntervalSince(startedAt)))
                        Text(String(format: "%02d:%02d", seconds / 60, seconds % 60))
                    }
                    .accessibilityLabel("Recording duration")
                } else {
                    Text("00:00")
                        .accessibilityLabel("Waiting for Gemini’s microphone")
                }
                Spacer(minLength: 0)
                Button(action: stop) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .frame(width: 48, height: 48)
                        .background(.white.opacity(0.12), in: Circle())
                        .overlay { Circle().strokeBorder(.white.opacity(0.13), lineWidth: 1) }
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop dictation")
            }
            .font(.system(size: 21, weight: .medium).monospacedDigit())
            .foregroundStyle(.white.opacity(0.79))
            .padding(.horizontal, 12)
        }
        .clipShape(Capsule())
        .overlay { Capsule().strokeBorder(.white.opacity(0.15), lineWidth: 1).allowsHitTesting(false) }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}

private struct VoiceGlow: NSViewRepresentable {
    let active: Bool

    func makeNSView(context: Context) -> GlowView { GlowView(frame: .zero) }
    func updateNSView(_ view: GlowView, context: Context) { view.animate(active) }
}

private final class GlowView: NSView {
    private let glows = [
        NSColor(srgbRed: 1, green: 0.69, blue: 0.27, alpha: 1),
        NSColor(srgbRed: 0.25, green: 0.9, blue: 1, alpha: 1),
        NSColor(srgbRed: 0.94, green: 0.39, blue: 0.78, alpha: 1),
        NSColor(srgbRed: 0.63, green: 0.46, blue: 1, alpha: 1)
    ].map { color in
        let gradient = CAGradientLayer()
        gradient.type = .radial
        gradient.startPoint = CGPoint(x: 0.5, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        gradient.colors = [color.withAlphaComponent(0.86).cgColor, color.withAlphaComponent(0.24).cgColor, color.withAlphaComponent(0).cgColor]
        gradient.locations = [0, 0.28, 1]
        return gradient
    }
    private var animating = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        glows.forEach { layer?.addSublayer($0) }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, glow) in glows.enumerated() {
            glow.bounds = CGRect(x: 0, y: 0, width: 126, height: CGFloat(61 + index * 8))
            glow.position = CGPoint(x: 62 + CGFloat(index) * 36, y: index == 1 ? 1 : -4)
        }
        CATransaction.commit()
    }

    func animate(_ active: Bool) {
        guard active != animating else { return }
        animating = active
        for (index, glow) in glows.enumerated() {
            guard active else { glow.removeAllAnimations(); continue }
            let sway = CAKeyframeAnimation(keyPath: "transform.translation.x")
            let direction = index.isMultiple(of: 2) ? 1 : -1
            sway.values = [0, 27 * direction, -22 * direction, 0]
            sway.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 3)
            sway.duration = 3.2 + Double(index) * 0.57
            sway.repeatCount = .infinity
            glow.add(sway, forKey: "sway")

            let pulse = CABasicAnimation(keyPath: "transform.scale.y")
            pulse.fromValue = 0.76
            pulse.toValue = 1.55
            pulse.duration = 1.4 + Double(index) * 0.23
            pulse.autoreverses = true
            pulse.repeatCount = .infinity
            pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            glow.add(pulse, forKey: "pulse")
        }
    }
}
