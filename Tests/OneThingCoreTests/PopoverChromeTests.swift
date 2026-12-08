import AppKit
import SwiftUI
import XCTest
@testable import OneThingCore

final class PopoverChromeTests:XCTestCase {
    @MainActor func testPopoverContentPerimeterIsTransparentInEveryStateAndTheme() async throws {
        _=NSApplication.shared
        for night in [false,true] {for state in [FocusAppState.idle,.focusing,.paused,.timeUp,.overtime,.feedback] {
            let session=try IslandPreviewSession(initialState:state,expanded:true),store=session.store
            var preferences=store.atlas;preferences.theme=night ? .night:.day;try store.saveAtlasPreferences(preferences)
            let host=NSHostingView(rootView:IslandView(store:store,presentation:.popover).fixedSize())
            host.sizingOptions=[.intrinsicContentSize]
            let window=NSWindow(contentRect:NSRect(x:-3000,y:0,width:376,height:600),styleMask:.borderless,backing:.buffered,defer:false)
            window.isReleasedWhenClosed=false;window.contentView=host;window.orderFront(nil)
            defer{window.close()}
            try await Task.sleep(for:.milliseconds(180));host.layoutSubtreeIfNeeded();window.setContentSize(host.intrinsicContentSize);host.layoutSubtreeIfNeeded()
            let bitmap=try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in:host.bounds));host.cacheDisplay(in:host.bounds,to:bitmap)
            let w=bitmap.pixelsWide,h=bitmap.pixelsHigh
            for (x,y) in [(2,2),(w-3,2),(2,h-3),(w-3,h-3),(w/2,2),(w/2,h-3),(2,h/2),(w-3,h/2)] {
                XCTAssertLessThanOrEqual(try XCTUnwrap(bitmap.colorAt(x:x,y:y)).alphaComponent,1/255,"Custom popover chrome at \(x),\(y) in \(state), night=\(night)")
            }
        }}
    }

    @MainActor func testRealPopoverUsesOnlySystemChromeAndMatchesAppearance() async throws {
        _=NSApplication.shared
        let session=try IslandPreviewSession(initialState:.idle,expanded:true)
        let controller=MenuBarController(store:session.store,onModeSelected:{_ in})
        let window=NSWindow(contentRect:NSRect(x:200,y:450,width:440,height:80),styleMask:[.titled],backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false
        let anchor=NSView(frame:NSRect(x:0,y:0,width:440,height:80));window.contentView=anchor;window.orderFront(nil)
        defer{controller.popover.close();window.close();NSStatusBar.system.removeStatusItem(controller.statusItem)}
        for night in [false,true] {
            var preferences=session.store.atlas;preferences.theme=night ? .night:.day;try session.store.saveAtlasPreferences(preferences);controller.refresh()
            controller.popover.show(relativeTo:NSRect(x:200,y:30,width:20,height:20),of:anchor,preferredEdge:.minY)
            try await Task.sleep(for:.milliseconds(350))
            let host=try XCTUnwrap(controller.popover.contentViewController?.view)
            XCTAssertFalse(controller.popover.animates)
            XCTAssertEqual(controller.popover.appearance?.name,night ? .darkAqua:.aqua)
            XCTAssertFalse(host.isOpaque)
            XCTAssertEqual(host.layer?.backgroundColor?.alpha,0)
            XCTAssertEqual(host.layer?.cornerRadius,0)
            XCTAssertEqual(host.layer?.shadowOpacity,0)
            XCTAssertFalse(host.subviews.contains{$0 is NSVisualEffectView})
            if let output=ProcessInfo.processInfo.environment["POPOVER_CAPTURE"],let frame=host.window?.contentView?.superview,
               let bitmap=frame.bitmapImageRepForCachingDisplay(in:frame.bounds) {
                frame.cacheDisplay(in:frame.bounds,to:bitmap)
                let folder=URL(fileURLWithPath:output);try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                try bitmap.representation(using:.png,properties:[:])?.write(to:folder.appendingPathComponent(night ? "popover-night.png":"popover-day.png"))
            }
            controller.popover.close()
        }
    }
}
