import AppKit
import SwiftUI

// MARK: - Native macOS Liquid Glass Container (macOS 26+ NSGlassEffectView with macOS 14-15 fallback)

struct LiquidGlassBackdrop: NSViewRepresentable {
    var cornerRadius: CGFloat = 26
    var tint: NSColor? = nil
    var clearStyle: Bool = false

    func makeNSView(context: Context) -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = clearStyle ? .clear : .regular
            glass.cornerRadius = cornerRadius
            glass.tintColor = tint
            return glass
        } else {
            let vfx = NSVisualEffectView()
            vfx.material = .hudWindow
            vfx.blendingMode = .behindWindow
            vfx.state = .active
            vfx.wantsLayer = true
            vfx.layer?.cornerRadius = cornerRadius
            vfx.layer?.masksToBounds = true
            return vfx
        }
    }

    func updateNSView(_ view: NSView, context: Context) {
        if #available(macOS 26.0, *), let glass = view as? NSGlassEffectView {
            glass.style = clearStyle ? .clear : .regular
            glass.cornerRadius = cornerRadius
            glass.tintColor = tint
        } else {
            view.layer?.cornerRadius = cornerRadius
        }
    }
}

// MARK: - Main Window Native Translucent Sidebar Backdrop

final class MainWindowBackdropView: NSView {
    private var glassView: NSView?
    private var fallbackVibrancy: NSVisualEffectView?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true

        if #available(macOS 26.0, *) {
            // True macOS Liquid Glass (.clear style with subtle readability tint) so wallpaper
            // shines vividly through Gemini's transparent sidebar while the main pane paints opaque CSS.
            let glass = NSGlassEffectView(frame: bounds)
            glass.style = .clear
            glass.cornerRadius = 0
            glass.tintColor = NSColor.black.withAlphaComponent(0.34)
            glass.autoresizingMask = [.width, .height]
            addSubview(glass)
            glassView = glass
        } else {
            let vfx = NSVisualEffectView(frame: bounds)
            vfx.material = .hudWindow
            vfx.blendingMode = .behindWindow
            vfx.state = .active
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
                ? NSColor.black.withAlphaComponent(0.34)
                : NSColor.white.withAlphaComponent(0.32)
        }
    }

    override func layout() {
        super.layout()
        glassView?.frame = bounds
        fallbackVibrancy?.frame = bounds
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
    let audioLevel: CGFloat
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
        TimelineView(.animation(paused: mode == .idle || reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let angle = reduceMotion ? 0 : (t * (mode == .listening ? 125 : 58)).truncatingRemainder(dividingBy: 360)
            let clamped = min(max(audioLevel, 0), 1)
            let colors = mode == .listening ? Self.siriColors : Self.geminiColors
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

            ZStack {
                // Inward-blooming Apple Intelligence edge aura clipped cleanly to the glass corner radius
                shape
                    .strokeBorder(
                        AngularGradient(colors: colors, center: .center, angle: .degrees(-angle * 0.65)),
                        lineWidth: mode == .listening ? (12 + clamped * 16) : 9
                    )
                    .blur(radius: mode == .listening ? (12 + clamped * 8) : 10)
                    .opacity(mode == .idle ? 0 : (mode == .listening ? (0.34 + clamped * 0.34) : 0.22))

                // Crisp luminous Liquid Glass bezel rim
                shape
                    .strokeBorder(
                        AngularGradient(colors: colors, center: .center, angle: .degrees(angle)),
                        lineWidth: mode == .listening ? (2.2 + clamped * 1.4) : 1.5
                    )
                    .opacity(mode == .idle ? 0 : (mode == .listening ? 0.96 : 0.68))
            }
            .clipShape(shape)
            .animation(.easeOut(duration: 0.18), value: mode)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Siri Reactive Audio Waveform

struct SiriWaveformBars: View {
    let audioLevel: CGFloat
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
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            waveformRow(time: timeline.date.timeIntervalSinceReferenceDate)
        }
    }

    private func waveformRow(time t: TimeInterval) -> some View {
        let level = Double(min(max(audioLevel, 0.06), 1.0))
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
