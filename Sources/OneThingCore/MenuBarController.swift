import AppKit
import SwiftUI

enum DisplayMode: String {
    case automatic, menuBar, debugNotch
}

@MainActor
final class MenuBarController: NSObject, NSPopoverDelegate {
    let statusItem: NSStatusItem
    let popover = NSPopover()
    var displayMode: DisplayMode = .automatic

    private let store: FocusStore
    private let onModeSelected: (DisplayMode) -> Void
    private var isMenuBarMode = false
    private var previousState: FocusAppState?
    private var wasExpanded = false
    private var renderedState: FocusAppState?
    private var renderedFrame = -1
    private var renderedScale: CGFloat = 0
    private var animationTask: Task<Void, Never>?

    init(store: FocusStore, onModeSelected: @escaping (DisplayMode) -> Void) {
        self.store = store
        self.onModeSelected = onModeSelected
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imageScaling = .scaleNone
        }

        popover.behavior = .transient
        popover.animates = false
        popover.appearance = NSAppearance(named: store.atlas.theme == .night ? .darkAqua : .aqua)
        popover.delegate = self
        let hostingController = NSHostingController(rootView: MenuBarPopoverContent(store: store) { [weak self] size in
            self?.resizePopover(to: size)
        })
        hostingController.sizingOptions = [.preferredContentSize]
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
        hostingController.view.layer?.isOpaque = false
        popover.contentViewController = hostingController
        resizePopover(to: hostingController.sizeThatFits(in: NSSize(width: CGFloat.greatestFiniteMagnitude,
                                                                   height: CGFloat.greatestFiniteMagnitude)))
        refresh()
        animationTask = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(210)) }
                catch { return }
                if self?.isMenuBarMode == true { self?.updateStatusItem() }
            }
        }
    }

    deinit { animationTask?.cancel() }

    func setMenuBarMode(_ enabled: Bool) {
        guard isMenuBarMode != enabled else { return }
        isMenuBarMode = enabled
        if enabled {
            previousState = nil
            wasExpanded = false
        } else {
            popover.close()
        }
        refresh()
    }

    func refresh() {
        popover.appearance = NSAppearance(named: store.atlas.theme == .night ? .darkAqua : .aqua)
        updateStatusItem()
        let stateChanged = previousState != store.appState
        let expansionRequested = store.isExpanded && !wasExpanded
        previousState = store.appState
        wasExpanded = store.isExpanded

        guard isMenuBarMode else { return }
        if (requiresDecision && stateChanged) || expansionRequested {
            showPopover(userInitiated: false)
        } else if popover.isShown && !requiresDecision && !store.isExpanded {
            popover.performClose(nil)
        }
    }

    func showFromUserRequest() {
        guard isMenuBarMode else { return }
        showPopover(userInitiated: true)
    }

    func popoverShouldClose(_ popover: NSPopover) -> Bool {
        !isMenuBarMode || !requiresDecision
    }

    func popoverDidClose(_ notification: Notification) {
        guard isMenuBarMode else { return }
        if !requiresDecision { store.isExpanded = false }
        wasExpanded = store.isExpanded
        previousState = store.appState
    }

    private var requiresDecision: Bool {
        store.appState == .timeUp || store.appState == .feedback
    }

    private func updateStatusItem() {
        guard let button = statusItem.button else { return }
        let reducedMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let frame = reducedMotion || !isMenuBarMode || store.appState == .paused
            ? 0 : Int(Date().timeIntervalSinceReferenceDate / 0.21) % 28
        let scale = button.window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        if renderedState != store.appState || renderedFrame != frame || renderedScale != scale {
            let renderer = ImageRenderer(content: CatSaucerView(state:store.appState,fixedTime:Double(frame)*0.21,renderScale:24/60.0))
            renderer.scale = scale
            if let image = renderer.nsImage {
                image.size = NSSize(width: 18.8, height: 20.4)
                image.isTemplate = false
                button.image = image
                renderedState = store.appState
                renderedFrame = frame
                renderedScale = scale
            }
        }

        let time = store.appState == .idle ? "—" : store.timerText
        let color = store.appState == .timeUp || store.appState == .overtime
            ? NSColor(Theme.overtime) : NSColor.labelColor
        button.attributedTitle = NSAttributedString(string: isMenuBarMode ? " \(time)" : "", attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold),
            .foregroundColor: color
        ])
        button.imagePosition = isMenuBarMode ? .imageLeft : .imageOnly
        button.toolTip = isMenuBarMode ? L("OneIsle · {0}\n右键打开显示设置", store.activeTask?.title ?? L("待机")) : L("OneIsle 显示设置")
        button.setAccessibilityLabel("OneIsle")
        button.setAccessibilityValue(isMenuBarMode ? "\(store.activeTask?.title ?? L("待机"))，\(time)" : L("显示设置"))
    }

    @objc private func statusItemClicked(_ sender: Any?) {
        let event = NSApp.currentEvent
        if !isMenuBarMode || event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showSettingsMenu()
            return
        }
        if popover.isShown {
            guard !requiresDecision else { return }
            store.isExpanded = false
            popover.performClose(sender)
        } else {
            showPopover(userInitiated: true)
        }
    }

    private func showPopover(userInitiated: Bool) {
        guard let button = statusItem.button else { return }
        store.isExpanded = true
        wasExpanded = true
        if userInitiated { NSApp.activate(ignoringOtherApps: true) }
        if !popover.isShown {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    private func resizePopover(to size: CGSize) {
        let size = NSSize(width: ceil(size.width), height: ceil(size.height))
        guard size.width > 0, size.height > 0, popover.contentSize != size else { return }
        popover.contentViewController?.preferredContentSize = size
        popover.contentSize = size
    }

    private func showSettingsMenu() {
        guard let button = statusItem.button else { return }
        let menu = NSMenu()
        func addMode(_ title: String, _ mode: DisplayMode) {
            let item = NSMenuItem(title: title, action: #selector(selectDisplayMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = displayMode == mode ? .on : .off
            menu.addItem(item)
        }
        addMode(L("自动适配屏幕"), .automatic)
        addMode(L("始终使用菜单栏"), .menuBar)
        #if DEBUG
        addMode(L("显示顶部胶囊（调试）"), .debugNotch)
        #endif
        menu.addItem(.separator())
        let settings=NSMenuItem(title:L("设置…"),action:#selector(openAtlasSettings(_:)),keyEquivalent:",")
        settings.target=self;menu.addItem(settings)
        let quit = NSMenuItem(title: L("退出 OneIsle"), action: #selector(quitApplication(_:)), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.minY), in: button)
    }

    @objc private func selectDisplayMode(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? String, let mode = DisplayMode(rawValue: rawValue) else { return }
        displayMode = mode
        onModeSelected(mode)
    }

    @objc private func openAtlasSettings(_ sender:Any?){store.showSettings()}

    @objc private func quitApplication(_ sender: Any?) {
        NSApp.terminate(sender)
    }
}

struct MenuBarPopoverContent: View {
    let store: FocusStore
    let onSizeChange: (CGSize) -> Void

    var body: some View {
        IslandView(store: store, presentation: .popover)
            .fixedSize(horizontal: true, vertical: true)
            .background(GeometryReader { geometry in
                Color.clear.preference(key: MenuBarPopoverSizeKey.self, value: geometry.size)
            })
            .onPreferenceChange(MenuBarPopoverSizeKey.self, perform: onSizeChange)
    }
}

private struct MenuBarPopoverSizeKey: PreferenceKey {
    static let defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) { value = nextValue() }
}
