import AppKit
import Observation

public enum OneThingApplication {
    @MainActor
    public static func run() {
        let app = NSApplication.shared
        let delegate = OneThingAppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.mainMenu = ApplicationMenu.make()
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
private final class OneThingAppDelegate: NSObject, NSApplicationDelegate {
    private var store: FocusStore?
    private var notch: NotchPanelController?
    private var menuBar: MenuBarController?
    private var atlasWindow: MapWindowController?
    private var settingsWindow: AtlasSettingsController?
    private var screenObserver: NSObjectProtocol?
    private var mode = DisplayMode.automatic

    func applicationDidFinishLaunching(_ notification: Notification) {
        NotificationCenter.default.addObserver(self,selector:#selector(updateLanguage),name:AppLanguage.changed,object:nil)
        do {
            var persistence = try PersistenceManager()
            #if DEBUG
            if let path = Bundle.main.object(forInfoDictionaryKey: "OneThingQADataPath") as? String {
                persistence = try PersistenceManager(fileURL: URL(fileURLWithPath: path))
            }
            #endif
            let store = try FocusStore(persistence: persistence, exporter: ObsidianExporter())
            self.store = store
            atlasWindow = MapWindowController(store:store)
            settingsWindow = AtlasSettingsController(store:store)
            store.showTasks = { [weak self] in self?.showInterface() }
            store.showAtlas = { [weak self] in self?.atlasWindow?.show() }
            store.showSettings = { [weak self] in self?.settingsWindow?.show() }
            notch = NotchPanelController(store: store) { [weak self] mode in
                self?.selectMode(mode)
            }
            menuBar = MenuBarController(store: store) { [weak self] mode in
                self?.selectMode(mode)
            }
            // Debug overrides are temporary; only the user's automatic/menu preference persists.
            mode = UserDefaults.standard.string(forKey: "OneThing.displayMode") == DisplayMode.menuBar.rawValue
                ? .menuBar : .automatic
            #if DEBUG
            // The QA bundle exercises a real screen-top panel even on a non-notched test Mac.
            if Bundle.main.object(forInfoDictionaryKey: "OneThingDebugNotch") as? Bool == true {
                mode = .debugNotch
            }
            #endif
            screenObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.adaptToScreen() }
            }
            adaptToScreen()
            observeStore()
            // Allow macOS to place the status item before anchoring the first popover.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.showInterface()
                #if DEBUG
                if Bundle.main.object(forInfoDictionaryKey:"OneThingQAOpenAtlas") as? Bool == true {self?.atlasWindow?.show()}
                #endif
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = L("无法读取 OneIsle 数据")
            alert.informativeText = L("现有文件没有被修改。请检查 ~/Library/Application Support/OneThing/data.json 后重新打开。\n\n{0}", error.localizedDescription)
            alert.addButton(withTitle: L("退出"))
            alert.runModal()
            NSApp.terminate(nil)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showInterface()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        NotificationCenter.default.removeObserver(self)
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        notch?.hide()
    }

    private func selectMode(_ mode: DisplayMode) {
        self.mode = mode
        if mode != .debugNotch {
            UserDefaults.standard.set(mode.rawValue, forKey: "OneThing.displayMode")
        }
        adaptToScreen()
    }
    @objc private func updateLanguage(){NSApp.mainMenu=ApplicationMenu.make();menuBar?.refresh()}

    private func adaptToScreen() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { notch?.hide(); return }
        let useNotch = mode == .debugNotch || (mode == .automatic && screen.safeAreaInsets.top > 0)
        menuBar?.displayMode = mode
        menuBar?.setMenuBarMode(!useNotch)
        if useNotch { notch?.show(on: screen) }
        else { notch?.hide() }
        refresh()
    }

    private func refresh() {
        notch?.refresh()
        menuBar?.refresh()
    }

    private func showInterface() {
        guard let store else { return }
        store.isExpanded = true
        adaptToScreen()
        menuBar?.showFromUserRequest()
    }

    private func observeStore() {
        guard let store else { return }
        withObservationTracking {
            _ = store.appState
            _ = store.timerText
            _ = store.isExpanded
            _ = store.activeTask?.id
            _ = store.atlas.theme
        } onChange: { [weak self] in
            DispatchQueue.main.async {
                self?.refresh()
                self?.observeStore()
            }
        }
    }
}
