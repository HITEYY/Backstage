import AppKit
import SwiftUI

/// Rich dark atmospheric gradient backdrop parameterized by an app's brand accent color.
public struct BackAtmosphericBackdrop: View {
    private let accent: Color
    private let secondary: Color
    private let active: Bool

    public init(accent: Color, secondary: Color? = nil, active: Bool = true) {
        self.accent = accent
        self.secondary = secondary ?? accent
        self.active = active
    }

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.07, blue: 0.12),
                    Color(red: 0.05, green: 0.06, blue: 0.10),
                    Color(red: 0.03, green: 0.04, blue: 0.07),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            LinearGradient(
                colors: [
                    accent.opacity(active ? 0.30 : 0.14),
                    accent.opacity(active ? 0.10 : 0.04),
                    .clear,
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [accent.opacity(active ? 0.38 : 0.14), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 220
            )
            RadialGradient(
                colors: [secondary.opacity(active ? 0.22 : 0.08), .clear],
                center: .bottomLeading,
                startRadius: 16,
                endRadius: 210
            )
        }
    }
}

/// Translucent frosted glass card with top-leading specular rim.
public struct BackAtmosphericCard: ViewModifier {
    private let radius: CGFloat
    private let tint: Color
    private let opacity: Double

    public init(radius: CGFloat = 14, tint: Color = .white, opacity: Double = 0.08) {
        self.radius = radius
        self.tint = tint
        self.opacity = opacity
    }

    public func body(content: Content) -> some View {
        content
            .background(
                tint.opacity(opacity),
                in: RoundedRectangle(cornerRadius: radius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.22), .white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
    }
}

public extension View {
    func backAtmosphericCard(radius: CGFloat = 14, tint: Color = .white, opacity: Double = 0.08) -> some View {
        modifier(BackAtmosphericCard(radius: radius, tint: tint, opacity: opacity))
    }

    /// Staggers a card's entrance smoothly from right to left (CleanMyMac-style cascade).
    func backStaggeredReveal(index: Int, offset: CGFloat = 22, step: Double = 0.045) -> some View {
        modifier(BackStaggeredReveal(index: index, offset: offset, step: step))
    }
}

/// Environment flag broadcast by `BackTopRightPanel` so inner cards can stagger
/// both their entrance (in) and reverse-cascade opacity exit (out).
@MainActor @Observable
public final class BackPanelPresentation {
    public var isClosing = false
    public init() {}
}

private struct BackPanelPresentationKey: EnvironmentKey {
    static let defaultValue: BackPanelPresentation? = nil
}

public extension EnvironmentValues {
    var backPanelPresentation: BackPanelPresentation? {
        get { self[BackPanelPresentationKey.self] }
        set { self[BackPanelPresentationKey.self] = newValue }
    }
}

private struct BackStaggeredReveal: ViewModifier {
    let index: Int
    let offset: CGFloat
    let step: Double
    @Environment(\.backPanelPresentation) private var presentation
    @State private var appeared = false

    func body(content: Content) -> some View {
        let closing = presentation?.isClosing ?? false
        let visible = appeared && !closing
        content
            .opacity(visible ? 1 : 0)
            .offset(x: visible ? 0 : (closing ? offset * 0.8 : offset))
            .animation(
                closing
                    ? .easeIn(duration: 0.13).delay(Double(max(0, 4 - index)) * 0.02)
                    : .timingCurve(0.22, 1, 0.36, 1, duration: 0.30).delay(Double(index) * step),
                value: visible
            )
            .onAppear {
                appeared = true
            }
            .onDisappear {
                appeared = false
            }
    }
}

/// Borderless panels refuse key status by default, which would block typing in the content.
private final class BackKeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Reports when the content asks for another size, such as after switching tabs.
private final class BackSizingHost<Content: View>: NSHostingView<Content> {
    var onSizeChange: (() -> Void)?

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        onSizeChange?()
    }
}

/// CleanMyMac-style floating panel that always anchors to the top-right corner
/// of the active screen, without a popover arrow, and auto-dismisses when clicking outside
/// or switching to another app.
@MainActor public final class BackTopRightPanel {
    private var panel: NSPanel?
    private var presentation = BackPanelPresentation()
    private var closeGeneration = 0
    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var resignObserver: NSObjectProtocol?
    private var cornerRadius: CGFloat

    public var isVisible: Bool {
        panel?.isVisible == true
    }

    public init(cornerRadius: CGFloat = 18) {
        self.cornerRadius = cornerRadius
    }

    public func toggle<Content: View>(@ViewBuilder content: () -> Content) {
        if isVisible {
            close()
        } else {
            show(content: content)
        }
    }

    public func show<Content: View>(@ViewBuilder content: () -> Content) {
        closeGeneration += 1
        presentation.isClosing = false
        let host = BackSizingHost(
            rootView: content()
                .environment(\.backPanelPresentation, presentation)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.22), .white.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
        )
        host.wantsLayer = true
        host.layer?.backgroundColor = NSColor.clear.cgColor

        let size = host.fittingSize
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let targetOrigin = NSPoint(
            x: visible.maxX - size.width - 12,
            y: visible.maxY - size.height - 10
        )

        let target: NSPanel
        if let existing = panel {
            target = existing
        } else {
            let p = BackKeyPanel(
                contentRect: NSRect(origin: targetOrigin, size: size),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            p.level = .floating
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = true
            p.isReleasedWhenClosed = false
            p.hidesOnDeactivate = false
            panel = p
            target = p
        }

        target.contentView = host
        target.setFrame(NSRect(origin: targetOrigin, size: size), display: true)
        target.alphaValue = 1
        let corner = NSPoint(x: visible.maxX - 12, y: visible.maxY - 10)
        host.onSizeChange = { [weak host, weak target] in
            // Resizing inside the layout pass that reported the change would recurse.
            DispatchQueue.main.async {
                guard let host, let target, target.contentView === host else { return }
                let size = host.fittingSize
                guard size.width > 0, size.height > 0, size != target.frame.size else { return }
                target.setFrame(NSRect(x: corner.x - size.width, y: corner.y - size.height,
                                       width: size.width, height: size.height), display: true)
            }
        }
        target.orderFrontRegardless()
        target.makeKey()
        NSApp.activate(ignoringOtherApps: true)

        if let layer = host.layer {
            let timing = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
            let slideOffset = min(56, size.width * 0.16)
            let move = CABasicAnimation(keyPath: "transform.translation.x")
            move.fromValue = slideOffset
            move.toValue = 0
            move.duration = 0.24
            move.timingFunction = timing
            layer.add(move, forKey: "slideIn")

            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 0.0
            fade.toValue = 1.0
            fade.duration = 0.20
            fade.timingFunction = timing
            layer.add(fade, forKey: "fadeIn")
        }

        installMonitors()
    }

    public func close() {
        removeMonitors()
        guard let panel, panel.isVisible, !presentation.isClosing else { return }
        closeGeneration += 1
        let gen = closeGeneration

        // Phase 1: individual cards fade out (1 -> 0) and drift right in reverse order
        presentation.isClosing = true

        // Phase 2: after cards clear, slide out the outer panel container last
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self, weak panel] in
            guard let self, let panel, self.closeGeneration == gen else { return }
            if let layer = panel.contentView?.layer {
                let timing = CAMediaTimingFunction(controlPoints: 0.4, 0.0, 1.0, 1.0)
                let move = CABasicAnimation(keyPath: "transform.translation.x")
                move.fromValue = 0
                move.toValue = min(56, panel.frame.width * 0.16)
                move.duration = 0.18
                move.timingFunction = timing
                move.isRemovedOnCompletion = false
                move.fillMode = .forwards
                layer.add(move, forKey: "slideOut")

                let fade = CABasicAnimation(keyPath: "opacity")
                fade.fromValue = 1.0
                fade.toValue = 0.0
                fade.duration = 0.16
                fade.timingFunction = timing
                fade.isRemovedOnCompletion = false
                fade.fillMode = .forwards
                layer.add(fade, forKey: "fadeOut")
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.19) { [weak self, weak panel] in
                guard let self, let panel, self.closeGeneration == gen else { return }
                panel.orderOut(nil)
                // Drop the content so hidden previews and timers stop.
                panel.contentView = nil
                panel.alphaValue = 1
                self.presentation.isClosing = false
            }
        }
    }

    private func installMonitors() {
        removeMonitors()
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self, let panel = self.panel, panel.isVisible else { return }
                if !panel.frame.contains(NSEvent.mouseLocation) {
                    self.close()
                }
            }
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // ESC
                self?.close()
                return nil
            }
            return event
        }
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.close()
            }
        }
    }

    private func removeMonitors() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
            self.resignObserver = nil
        }
    }
}
