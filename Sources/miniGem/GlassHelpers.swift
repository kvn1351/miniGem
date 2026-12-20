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
    private let sidebarGlass = NSVisualEffectView()
    private let mainPaneBackground = NSView()
    private let divider = NSView()
    private var sidebarWidth: CGFloat = 0

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true

        // True native macOS behind-window translucent sidebar glass
        sidebarGlass.material = .sidebar
        sidebarGlass.blendingMode = .behindWindow
        sidebarGlass.state = .active
        addSubview(sidebarGlass)

        // Opaque chat surface backing the right-hand main canvas so ONLY the sidebar is translucent
        mainPaneBackground.wantsLayer = true
        mainPaneBackground.layer?.backgroundColor = NSColor(srgbRed: 0.075, green: 0.075, blue: 0.078, alpha: 1).cgColor
        addSubview(mainPaneBackground)

        // Subtle macOS hairline separator between translucent sidebar and chat surface
        divider.wantsLayer = true
        divider.layer?.backgroundColor = NSColor.separatorColor.cgColor
        divider.isHidden = true
        addSubview(divider)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    func updateLayout(sidebarWidth width: CGFloat, surfaceColor: NSColor?, isDark: Bool) {
        if let surfaceColor {
            mainPaneBackground.layer?.backgroundColor = surfaceColor.cgColor
        } else {
            mainPaneBackground.layer?.backgroundColor = (
                isDark
                    ? NSColor(srgbRed: 0.075, green: 0.075, blue: 0.078, alpha: 1)
                    : NSColor.white
            ).cgColor
        }
        divider.layer?.backgroundColor = (
            isDark
                ? NSColor.white.withAlphaComponent(0.11)
                : NSColor.black.withAlphaComponent(0.09)
        ).cgColor

        let clamped = max(0, width)
        if abs(clamped - sidebarWidth) > 0.5 {
            sidebarWidth = clamped
            needsLayout = true
            layoutSubtreeIfNeeded()
        }
    }

    override func layout() {
        super.layout()
        let clampedSidebar = min(max(0, sidebarWidth), bounds.width)
        if clampedSidebar > 8 {
            sidebarGlass.isHidden = false
            sidebarGlass.frame = NSRect(x: 0, y: 0, width: clampedSidebar, height: bounds.height)
            mainPaneBackground.frame = NSRect(x: clampedSidebar, y: 0, width: bounds.width - clampedSidebar, height: bounds.height)
            divider.isHidden = false
            divider.frame = NSRect(x: clampedSidebar - 0.5, y: 0, width: 1, height: bounds.height)
        } else {
            sidebarGlass.isHidden = true
            mainPaneBackground.frame = bounds
            divider.isHidden = true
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
            let pulse = mode == .listening ? (0.45 + clamped * 0.55) : (mode == .thinking ? 0.38 : 0.0)
            let colors = mode == .listening ? Self.siriColors : Self.geminiColors
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

            ZStack {
                // Soft outer ambient halo
                shape
                    .stroke(
                        AngularGradient(colors: colors, center: .center, angle: .degrees(angle)),
                        lineWidth: mode == .listening ? (4.0 + clamped * 6.0) : 3.0
                    )
                    .blur(radius: mode == .listening ? (8 + clamped * 8) : 7)
                    .opacity(mode == .idle ? 0 : pulse * 0.85)

                // Crisp luminous Liquid Glass rim
                shape
                    .strokeBorder(
                        AngularGradient(colors: colors, center: .center, angle: .degrees(angle)),
                        lineWidth: mode == .listening ? (1.8 + clamped * 1.4) : 1.4
                    )
                    .opacity(mode == .idle ? 0 : (mode == .listening ? 0.95 : 0.65))

                // Subtle inner edge wash when voice is active
                if mode == .listening {
                    shape
                        .strokeBorder(
                            AngularGradient(colors: colors, center: .center, angle: .degrees(-angle * 0.65)),
                            lineWidth: 10 + clamped * 12
                        )
                        .blur(radius: 14)
                        .clipShape(shape)
                        .opacity(0.20 + clamped * 0.24)
                }
            }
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
