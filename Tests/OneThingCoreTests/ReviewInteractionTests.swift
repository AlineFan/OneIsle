import AppKit
import SwiftUI
import XCTest
@testable import OneThingCore

final class ReviewInteractionTests:XCTestCase {
    @MainActor func testSingleSubmitArchivesEmptyOrWrittenNotesByClickAndShortcut() async throws {
        _ = NSApplication.shared
        for interrupted in [false,true] {for note in ["", "  今天完成了原型验证  "] {for shortcut in [false,true] {
            let session=try IslandPreviewSession(initialState:.focusing,expanded:true),store=session.store
            let id=try XCTUnwrap(store.activeTask?.id),count=store.history.count
            if interrupted {store.interruptTask()} else {store.interruptForFeedback()}
            let host=NSHostingController(rootView:IslandView(store:store,presentation:.popover,fixedAnimationFrame:0).fixedSize())
            let window=NSWindow(contentRect:NSRect(x:-3000,y:100,width:376,height:600),styleMask:.borderless,backing:.buffered,defer:false)
            window.isReleasedWhenClosed=false;window.contentViewController=host;window.makeKeyAndOrderFront(nil)
            defer{window.close()}
            try await Task.sleep(for:.milliseconds(300));host.view.layoutSubtreeIfNeeded()
            let editor=try XCTUnwrap(findEditor(host.view))
            window.makeFirstResponder(editor)
            if !note.isEmpty {editor.insertText(note,replacementRange:NSRange(location:0,length:0))}
            try await Task.sleep(for:.milliseconds(200))
            if let folder=ProcessInfo.processInfo.environment["PANEL_CAPTURE"],!shortcut {
                let url=URL(fileURLWithPath:folder);try FileManager.default.createDirectory(at:url,withIntermediateDirectories:true)
                let bitmap=try XCTUnwrap(host.view.bitmapImageRepForCachingDisplay(in:host.view.bounds));host.view.cacheDisplay(in:host.view.bounds,to:bitmap)
                try XCTUnwrap(bitmap.representation(using:.png,properties:[:])).write(to:url.appendingPathComponent("review-\(interrupted ? "interrupt":"complete")-\(note.isEmpty ? "empty":"note").png"))
            }
            if shortcut {
                let event=try XCTUnwrap(NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:.command,timestamp:0,windowNumber:window.windowNumber,context:nil,characters:"\r",charactersIgnoringModifiers:"\r",isARepeat:false,keyCode:36))
                XCTAssertTrue(window.performKeyEquivalent(with:event))
            } else {clickFooter(x:320,editor:editor,host:host.view,window:window)}
            try await Task.sleep(for:.milliseconds(150))
            XCTAssertEqual(store.history.count,count+1,"interrupted=\(interrupted), shortcut=\(shortcut)")
            XCTAssertNil(store.activeTask)
            XCTAssertEqual(store.history.first?.notes,note.trimmingCharacters(in:.whitespacesAndNewlines))
            XCTAssertEqual(store.history.first?.outcome,interrupted ? .interrupted:.completedEarly)
            XCTAssertEqual(store.tasks.contains{$0.id==id},interrupted)
        }}}
    }

    @MainActor func testReturnKeepsTaskAndElapsedTimeAndToggleLabelIsClickable() async throws {
        _ = NSApplication.shared
        for interrupted in [false,true] {
            let session=try IslandPreviewSession(initialState:.focusing,expanded:true),store=session.store
            let active=store.activeTask,elapsed=store.elapsedSeconds,count=store.history.count
            if interrupted {store.interruptTask()} else {store.interruptForFeedback()}
            let host=NSHostingController(rootView:IslandView(store:store,presentation:.popover,fixedAnimationFrame:0).fixedSize())
            let window=NSWindow(contentRect:NSRect(x:-3000,y:100,width:376,height:600),styleMask:.borderless,backing:.buffered,defer:false)
            window.isReleasedWhenClosed=false;window.contentViewController=host;window.makeKeyAndOrderFront(nil)
            defer{window.close()}
            try await Task.sleep(for:.milliseconds(300));host.view.layoutSubtreeIfNeeded()
            let editor=try XCTUnwrap(findEditor(host.view))
            if interrupted {
                XCTAssertTrue(store.returnInterruptedToQueue)
                clickFooter(x:91,editor:editor,host:host.view,window:window)
                XCTAssertFalse(store.returnInterruptedToQueue)
                clickFooter(x:91,editor:editor,host:host.view,window:window)
                XCTAssertTrue(store.returnInterruptedToQueue)
            }
            clickFooter(x:interrupted ? 250:36,editor:editor,host:host.view,window:window)
            XCTAssertEqual(store.appState,.focusing)
            XCTAssertEqual(store.activeTask,active)
            XCTAssertEqual(store.elapsedSeconds,elapsed)
            XCTAssertEqual(store.history.count,count)
        }
    }
    @MainActor private func findEditor(_ view:NSView)->NSTextView? {
        if let editor=view as? NSTextView{return editor}
        return view.subviews.compactMap{findEditor($0)}.first
    }
    @MainActor private func clickFooter(x:CGFloat,editor:NSTextView,host:NSView,window:NSWindow) {
        let scroll=editor.enclosingScrollView!
        let bottom=scroll.convert(scroll.bounds,to:nil).minY
        let point=NSPoint(x:host.convert(NSPoint(x:x,y:0),to:nil).x,y:bottom-27)
        for type in [NSEvent.EventType.leftMouseDown,.leftMouseUp] {
            window.sendEvent(NSEvent.mouseEvent(with:type,location:point,modifierFlags:[],timestamp:0,windowNumber:window.windowNumber,context:nil,eventNumber:0,clickCount:1,pressure:1)!)
        }
    }
}
