import AppKit
import SwiftUI

// MARK: - Main Window Native Translucent Sidebar Backdrop

final class MainWindowBackdropView: NSView {
    private var glassView: NSView?
    private var fallbackVibrancy: NSVisualEffectView?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true

        if #available(macOS 26.0, *) {
            // Regular macOS Liquid Glass: creamy frosted blur that softens background windows
            // while remaining visibly more translucent than standard .sidebar vibrancy.
            let glass = NSGlassEffectView(frame: bounds)
            glass.style = .regular
            glass.cornerRadius = 0
            glass.tintColor = NSColor.black.withAlphaComponent(0.16)
            glass.autoresizingMask = [.width, .height]
            addSubview(glass)
            glassView = glass
        } else {
            let vfx = NSVisualEffectView(frame: bounds)
            vfx.material = .hudWindow
            vfx.blendingMode = .behindWindow
            vfx.state = .followsWindowActiveState
            vfx.autoresizingMask = [.width, .height]
            addSubview(vfx)
            fallbackVibrancy = vfx
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    func setEmbeddedWebView(_ webView: NSView) {
        webView.frame = bounds
        webView.autoresizingMask = [.width, .height]
        if #available(macOS 26.0, *), let glass = glassView as? NSGlassEffectView {
            glass.contentView = webView
        } else {
            addSubview(webView)
        }
    }

    func updateAppearance(isDark: Bool) {
        if #available(macOS 26.0, *), let glass = glassView as? NSGlassEffectView {
            glass.tintColor = isDark
                ? NSColor.black.withAlphaComponent(0.16)
                : NSColor.white.withAlphaComponent(0.24)
        }
    }
}

// MARK: - Siri / Apple Intelligence Iridescent Glow Border

struct SiriGlowOverlay: View {
    enum Mode: Equatable {
        case idle
        case listening
        case thinking
    }

    let mode: Mode
    @ObservedObject var levelMeter: AudioLevelMeter
    var isVisible: Bool = true
    var cornerRadius: CGFloat = 26

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let siriColors: [Color] = [
        Color(red: 0.25, green: 0.78, blue: 1.00), // cyan
        Color(red: 0.45, green: 0.48, blue: 1.00), // indigo
        Color(red: 0.78, green: 0.36, blue: 0.98), // violet
        Color(red: 1.00, green: 0.42, blue: 0.68), // magenta
        Color(red: 1.00, green: 0.68, blue: 0.34), // warm amber
        Color(red: 0.34, green: 0.88, blue: 0.85), // aqua
        Color(red: 0.25, green: 0.78, blue: 1.00), // wrap seamlessly
    ]

    private static let geminiColors: [Color] = [
        Color(red: 0.28, green: 0.58, blue: 1.00),
        Color(red: 0.62, green: 0.44, blue: 1.00),
        Color(red: 0.22, green: 0.82, blue: 0.98),
        Color(red: 0.84, green: 0.45, blue: 0.92),
        Color(red: 0.28, green: 0.58, blue: 1.00),
    ]

    var body: some View {
        if mode != .idle && isVisible {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let speed: Double = mode == .listening ? 125 : 58
                // Independent modulo-360 phases prevent the counter-rotating aura from snapping on wrap
                let rimAngle = reduceMotion ? 0 : (t * speed).truncatingRemainder(dividingBy: 360)
                let auraAngle = reduceMotion ? 0 : -(t * speed * 0.65).truncatingRemainder(dividingBy: 360)
                let clamped = mode == .listening ? min(max(levelMeter.level, 0), 1) : 0
                let colors = mode == .listening ? Self.siriColors : Self.geminiColors
                let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

                ZStack {
                    // Fixed blur radius + opacity/width modulation avoids per-frame blur kernel rebuilds
                    shape
                        .strokeBorder(
                            AngularGradient(colors: colors, center: .center, angle: .degrees(auraAngle)),
                            lineWidth: mode == .listening ? (12 + clamped * 14) : 9
                        )
                        .blur(radius: 12)
                        .opacity(mode == .listening ? (0.34 + clamped * 0.36) : 0.22)

                    // Crisp luminous Liquid Glass bezel rim
                    shape
                        .strokeBorder(
                            AngularGradient(colors: colors, center: .center, angle: .degrees(rimAngle)),
                            lineWidth: mode == .listening ? (2.2 + clamped * 1.4) : 1.5
                        )
                        .opacity(mode == .listening ? 0.96 : 0.68)
                }
                .clipShape(shape)
            }
            .allowsHitTesting(false)
            .transition(.opacity.animation(.easeOut(duration: 0.18)))
        }
    }
}

// MARK: - Siri Reactive Audio Waveform

struct SiriWaveformBars: View {
    @ObservedObject var levelMeter: AudioLevelMeter
    var isVisible: Bool = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let barCount = 5
    private let colors: [Color] = [
        Color(red: 0.26, green: 0.80, blue: 1.0),
        Color(red: 0.52, green: 0.46, blue: 1.0),
        Color(red: 0.92, green: 0.38, blue: 0.80),
        Color(red: 1.0, green: 0.62, blue: 0.36),
        Color(red: 0.30, green: 0.86, blue: 0.88),
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || !isVisible)) { timeline in
            waveformRow(time: timeline.date.timeIntervalSinceReferenceDate)
        }
    }

    private func waveformRow(time t: TimeInterval) -> some View {
        let level = Double(min(max(levelMeter.level, 0.06), 1.0))
        return HStack(spacing: 3) {
            ForEach(0..<barCount, id: \.self) { idx in
                Capsule()
                    .fill(colors[idx % colors.count])
                    .frame(width: 3, height: barHeight(index: idx, time: t, level: level))
            }
        }
        .frame(height: 20)
    }

    private func barHeight(index idx: Int, time t: TimeInterval, level: Double) -> CGFloat {
        let phase = Double(idx) * 0.95
        let wave: Double = reduceMotion ? 0.6 : (0.5 + 0.5 * sin(t * 7.2 + phase))
        let centerWeight: Double = 1.0 - abs(Double(idx) - 2.0) * 0.16
        let rawHeight = 5.0 + 14.0 * level * (0.45 + 0.55 * wave) * centerWeight
        return max(5, CGFloat(rawHeight))
    }
}
