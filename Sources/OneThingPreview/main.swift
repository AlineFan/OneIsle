import AppKit
import OneThingCore
import SwiftUI

struct OneThingPreviewApp: App {
    var body: some Scene {
        WindowGroup("One Thing · Preview") {
            OneThingPreviewRoot()
                .frame(minWidth: 600, minHeight: 480)
                .background(PreviewWindowConfiguration())
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1000, height: 700)
    }
}

private struct PreviewWindowConfiguration: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { WindowView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class WindowView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.standardWindowButton(.closeButton)?.isHidden = true
            window?.standardWindowButton(.miniaturizeButton)?.isHidden = true
            window?.standardWindowButton(.zoomButton)?.isHidden = true
            window?.isMovableByWindowBackground = true
            if window != nil {
                NSApplication.shared.setActivationPolicy(.regular)
                NSApplication.shared.activate(ignoringOtherApps: true)
            }
        }
    }
}

OneThingPreviewApp.main()
