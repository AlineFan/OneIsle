import AppKit
import SwiftUI
import WebKit
import XCTest
@testable import OneThingCore

final class PanelLayoutTests:XCTestCase {
    func testCompactTimerKeepsHoursAndOvertimeUnambiguous() {
        XCTAssertEqual(PanelTimer.text(seconds:1500),"25:00")
        XCTAssertEqual(PanelTimer.text(seconds:3600),"1:00:00")
        XCTAssertEqual(PanelTimer.text(seconds:3661),"1:01:01")
        XCTAssertEqual(PanelTimer.text(seconds:65,overtime:true),"+01:05")
        XCTAssertEqual(PanelTimer.text(seconds:-1),"00:00")
    }

    @MainActor func testNativeCaptureAndTabsKeepCurrentFocus() async throws {
        _ = NSApplication.shared
        let session=try IslandPreviewSession(initialState:.focusing,expanded:true),store=session.store
        let active=store.activeTask,initialTasks=store.tasks.count,nextTask=store.tasks[0]
        let domain=store.achievementAtlas.activeDomain
        try store.updateAchievementAtlas{world in
            world.addMilestone(title:"发布第一套课程",steps:15,kind:.academyHall,at:domain.center,domain:domain)
        }
        let host=NSHostingView(rootView:IslandView(store:store,presentation:.popover,fixedAnimationFrame:0).fixedSize())
        host.sizingOptions=[.intrinsicContentSize]
        let window=NSWindow(contentRect:NSRect(x:-3000,y:100,width:376,height:600),styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false;window.contentView=host;window.orderFront(nil)
        defer{window.close()}
        func settle() async throws {
            try await Task.sleep(for:.milliseconds(400))
            host.layoutSubtreeIfNeeded();window.setContentSize(host.intrinsicContentSize);host.layoutSubtreeIfNeeded()
        }
        func capture(_ name:String) throws {
            guard let directory=ProcessInfo.processInfo.environment["PANEL_CAPTURE"] else{return}
            let url=URL(fileURLWithPath:directory);try FileManager.default.createDirectory(at:url,withIntermediateDirectories:true)
            let bitmap=try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in:host.bounds));host.cacheDisplay(in:host.bounds,to:bitmap)
            try XCTUnwrap(bitmap.representation(using:.png,properties:[:])).write(to:url.appendingPathComponent(name+".png"))
        }
        func click(_ x:CGFloat,_ top:CGFloat) {
            let point=host.convert(NSPoint(x:x,y:host.isFlipped ? top:host.bounds.height-top),to:nil)
            for type in [NSEvent.EventType.leftMouseDown,.leftMouseUp] {
                window.sendEvent(NSEvent.mouseEvent(with:type,location:point,modifierFlags:[],timestamp:0,windowNumber:window.windowNumber,context:nil,eventNumber:0,clickCount:1,pressure:1)!)
            }
        }
        try await settle()
        let originalHeight=host.bounds.height
        click(110,originalHeight-28)
        try await settle()
        XCTAssertGreaterThan(host.bounds.height,originalHeight,"Focusing capture reveals binding and duration")
        try capture("capture-expanded")
        let field=try XCTUnwrap(window.firstResponder as? NSTextView)
        let pasteboard=NSPasteboard(name:NSPasteboard.Name("panel-test-\(UUID())"))
        defer{pasteboard.releaseGlobally()}
        pasteboard.setString("粘贴的新任务",forType:.string)
        XCTAssertTrue(field.readSelection(from:pasteboard))
        try await settle()
        window.sendEvent(NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[],timestamp:0,windowNumber:window.windowNumber,context:nil,characters:"\r",charactersIgnoringModifiers:"\r",isARepeat:false,keyCode:36)!)
        try await settle()
        XCTAssertEqual(store.tasks.count,initialTasks+1)
        XCTAssertEqual(store.tasks.last?.title,"粘贴的新任务")
        XCTAssertEqual(store.activeTask,active)
        XCTAssertEqual(host.bounds.height,originalHeight,accuracy:1)
        // Switching all four segments must not change focus or reset the miniature.
        func web(_ view:NSView)->WKWebView? {if let w=view as? WKWebView{return w};return view.subviews.compactMap{web($0)}.first}
        let miniature=try XCTUnwrap(web(host))
        for x:CGFloat in [145,233,321,57] {
            click(x,host.bounds.height-261)
            try await settle()
            XCTAssertEqual(store.activeTask,active)
            XCTAssertTrue(web(host) === miniature)
            XCTAssertEqual(miniature.isHidden,x != 57)
            try capture("tab-\(Int(x))")
        }
        click(321,host.bounds.height-261)
        try await settle()
        store.pause();try await settle();XCTAssertTrue(miniature.isHidden,"Pausing keeps the manually chosen history tab")
        store.resume();try await settle();XCTAssertTrue(miniature.isHidden,"Resuming keeps the manually chosen history tab")
        // Selecting a todo tab actually exposes the queue: clicking a task requests
        // replacement instead of silently interrupting the current focus.
        click(145,host.bounds.height-261)
        try await settle()
        click(100,host.bounds.height-212)
        try await settle()
        XCTAssertEqual(store.activeTask,active)
        try capture("replace-confirmation")
        click(311,host.bounds.height-212)
        try await settle()
        XCTAssertEqual(store.activeTask?.id,nextTask.id)
        XCTAssertTrue(store.isExpanded)
        XCTAssertFalse(miniature.isHidden,"Replacement returns to the map tab")
        XCTAssertTrue(store.tasks.contains{$0.id==active?.id},"Replacement returns the old focus to the queue")
    }

    @MainActor func testPanelStatesFitAndCaptureDayNightWithoutMutatingMap() async throws {
        _ = NSApplication.shared
        for night in [false,true] {
            for state in [FocusAppState.idle,.focusing,.paused,.timeUp,.overtime,.feedback] {
                let session=try IslandPreviewSession(initialState:.idle,expanded:true),store=session.store
                if state != .idle {
                    let task=store.tasks[0]
                    try store.updateTask(id:task.id,title:"让 AI 输出的 UI 提升很多的系统提示词方法论",plannedSeconds:1500,domainID:store.achievementAtlas.activeDomainID)
                    store.startTask(id:task.id)
                    session.advance(state == .timeUp || state == .overtime ? 1500:245)
                    switch state {
                    case .paused:store.pause()
                    case .overtime:store.continueOvertime();session.advance(65)
                    case .feedback:store.interruptForFeedback()
                    default:break
                    }
                }
                store.isExpanded=true
                var prefs=store.atlas;prefs.theme=night ? .night:.day;try store.saveAtlasPreferences(prefs)
                let map=store.achievementAtlas
                let root=IslandView(store:store,presentation:.popover,fixedAnimationFrame:0).fixedSize()
                let host=NSHostingView(rootView:root);host.sizingOptions=[.intrinsicContentSize]
                let window=NSWindow(contentRect:NSRect(x:-3000,y:100,width:376,height:600),styleMask:.borderless,backing:.buffered,defer:false)
                window.isReleasedWhenClosed=false;window.contentView=host;window.orderFront(nil)
                defer{window.close()}
                try await Task.sleep(for:.milliseconds(450))
                host.layoutSubtreeIfNeeded()
                let size=host.intrinsicContentSize
                XCTAssertEqual(size.width,376)
                XCTAssertGreaterThan(size.height,300)
                XCTAssertLessThan(size.height,650,"The panel must fit a laptop screen in \(state)")
                window.setContentSize(size);host.setFrameSize(size);host.layoutSubtreeIfNeeded()
                func webView(_ view:NSView)->WKWebView? {if let web=view as? WKWebView{return web};return view.subviews.compactMap{webView($0)}.first}
                if let web=webView(host),!web.isHidden {
                    var rendered=false
                    for _ in 0..<60 {
                        if let count=try? await web.evaluateJavaScript("window.__atlas?.inspect().frames"),let frames=count as? Int,frames>1 {rendered=true;break}
                        try await Task.sleep(for:.milliseconds(100))
                    }
                    XCTAssertTrue(rendered,"Live miniature must render in \(state)")
                }
                try await Task.sleep(for:.milliseconds(200))
                XCTAssertEqual(store.achievementAtlas,map,"Panel rendering must not edit the map")
                XCTAssertEqual(store.appState,state)
                if let directory=ProcessInfo.processInfo.environment["PANEL_CAPTURE"] {
                    let url=URL(fileURLWithPath:directory);try FileManager.default.createDirectory(at:url,withIntermediateDirectories:true)
                    let bitmap=try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in:host.bounds));host.cacheDisplay(in:host.bounds,to:bitmap)
                    try XCTUnwrap(bitmap.representation(using:.png,properties:[:])).write(to:url.appendingPathComponent("\(night ? "night":"day")-\(state).png"))
                }
            }
        }
    }
}
