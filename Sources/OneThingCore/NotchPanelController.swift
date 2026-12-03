import AppKit
import SwiftUI

@MainActor
final class NotchPanelController {
    let panel: NSPanel
    private let store: FocusStore
    private let hostingView: TransparentNotchHostingView
    private var targetScreen: NSScreen?
    private var contentSize = CGSize(width: 356 + NotchPanelContent.shadowInset * 2,
                                     height: 97 + NotchPanelContent.shadowBottom)
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?

    init(store: FocusStore, onModeSelected: @escaping (DisplayMode) -> Void = { _ in }) {
        self.store = store
        panel = NotchPanel(
            contentRect: CGRect(origin: .zero, size: contentSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        hostingView = TransparentNotchHostingView(rootView: NotchPanelContent(store: store, onModeSelected: onModeSelected))
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // Only SwiftUI draws the capsule shadow. A second window shadow creates a rectangle.
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.acceptsMouseMovedEvents = true
        panel.animationBehavior = .none
        panel.title = "One Thing"
        hostingView.sizingOptions = [.intrinsicContentSize]
        hostingView.safeAreaRegions = []
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        hostingView.layer?.isOpaque = false
        panel.contentView = hostingView
        hostingView.sizeDidChange = { [weak self] size in
            self?.updateContentSize(size)
        }
    }

    deinit {
        if let globalMouseMonitor { NSEvent.removeMonitor(globalMouseMonitor) }
        if let localMouseMonitor { NSEvent.removeMonitor(localMouseMonitor) }
    }

    func show(on screen: NSScreen) {
        targetScreen = screen
        hostingView.layoutSubtreeIfNeeded()
        updateContentSize(hostingView.intrinsicContentSize)
        refresh()
        installMouseMonitors()
        // Never makeKeyAndOrderFront or activate the application on automatic presentation.
        panel.orderFrontRegardless()
        updateMousePassthrough()
    }

    func hide() {
        panel.orderOut(nil)
        panel.ignoresMouseEvents = false
        removeMouseMonitors()
    }

    func refresh() {
        guard let screen = targetScreen else { return }
        hostingView.layoutSubtreeIfNeeded()
        let idealSize = hostingView.intrinsicContentSize
        if idealSize.width > 0, idealSize.height > 0 {
            contentSize = CGSize(width: ceil(idealSize.width), height: ceil(idealSize.height))
        }
        let scale = screen.backingScaleFactor
        let width = ceil(contentSize.width * scale) / scale
        let height = ceil(contentSize.height * scale) / scale
        let x = ((screen.frame.midX - width / 2) * scale).rounded() / scale
        let frame = CGRect(x: x, y: screen.frame.maxY - height, width: width, height: height)
        if panel.frame != frame {
            panel.setFrame(frame, display: true)
        }
        updateMousePassthrough()
    }

    private func updateContentSize(_ size: CGSize) {
        guard size.width.isFinite, size.height.isFinite,
              size.width > 0, size.height > 0 else { return }
        let rounded = CGSize(width: ceil(size.width), height: ceil(size.height))
        guard rounded != contentSize else { return }
        contentSize = rounded
        refresh()
    }

    private func installMouseMonitors() {
        guard globalMouseMonitor == nil, localMouseMonitor == nil else { return }
        let mouseEvents: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown, .mouseMoved]
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mouseEvents) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.updateMousePassthrough()
                guard event.type != .mouseMoved, !self.islandFrame.contains(NSEvent.mouseLocation) else { return }
                self.collapseFromOutsideClick()
            }
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: mouseEvents) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.updateMousePassthrough()
                if event.type != .mouseMoved, event.window !== self.panel { self.collapseFromOutsideClick() }
            }
            return event
        }
    }

    private var islandFrame: CGRect {
        CGRect(x: panel.frame.minX + NotchPanelContent.shadowInset,
               y: panel.frame.minY + NotchPanelContent.shadowBottom,
               width: max(0, panel.frame.width - NotchPanelContent.shadowInset * 2),
               height: max(0, panel.frame.height - NotchPanelContent.shadowBottom))
    }

    private func updateMousePassthrough() {
        // Transparent shadow margins must never intercept clicks intended for another app.
        panel.ignoresMouseEvents = !islandFrame.contains(NSEvent.mouseLocation)
    }

    private func removeMouseMonitors() {
        if let globalMouseMonitor { NSEvent.removeMonitor(globalMouseMonitor) }
        if let localMouseMonitor { NSEvent.removeMonitor(localMouseMonitor) }
        globalMouseMonitor = nil
        localMouseMonitor = nil
    }

    private func collapseFromOutsideClick() {
        guard panel.isVisible, !store.isAtlasPresented, store.appState != .timeUp, store.appState != .feedback else { return }
        store.isExpanded = false
        if panel.isKeyWindow {
            panel.makeFirstResponder(nil)
            panel.resignKey()
        }
    }
}

private final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        // Borderless content may occupy the menu-bar strip, including y == screen.frame.maxY.
        frameRect
    }

}

private final class TransparentNotchHostingView: NSHostingView<NotchPanelContent> {
    var sizeDidChange: ((CGSize) -> Void)?
    private var reportedSize: CGSize = .zero
    override var isOpaque: Bool { false }

    override func layout() {
        super.layout()
        let size = intrinsicContentSize
        guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0,
              size != reportedSize else { return }
        reportedSize = size
        DispatchQueue.main.async { [weak self] in self?.sizeDidChange?(size) }
    }
}

private struct NotchPanelContent: View {
    static let shadowInset: CGFloat = 128
    static let shadowBottom: CGFloat = 160
    let store: FocusStore
    let onModeSelected: (DisplayMode) -> Void

    var body: some View {
        IslandView(store: store)
            .contextMenu {
                Button("自动适配屏幕") { onModeSelected(.automatic) }
                Button("始终使用菜单栏") { onModeSelected(.menuBar) }
                #if DEBUG
                Button("显示顶部胶囊（调试）") { onModeSelected(.debugNotch) }
                #endif
                Divider()
                Button("退出 One Thing") { NSApp.terminate(nil) }
            }
            .padding(.horizontal, Self.shadowInset)
            .padding(.bottom, Self.shadowBottom)
            .fixedSize(horizontal: true, vertical: true)
            .preferredColorScheme(store.atlas.theme == .night ? .dark:.light)
    }
}

