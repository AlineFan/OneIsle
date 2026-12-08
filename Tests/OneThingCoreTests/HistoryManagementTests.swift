import AppKit
import SwiftUI
import XCTest
@testable import OneThingCore

final class HistoryManagementTests:XCTestCase {
    private func record(_ title:String="记录",at date:Date=Date(timeIntervalSince1970:1700000000))->FocusRecord {
        FocusRecord(id:UUID(),task:FocusTask(title:title,plannedSeconds:1500),startedAt:date,endedAt:date.addingTimeInterval(60),focusedSeconds:60,overtimeSeconds:0,tags:[],notes:"第一行\n第二行",outcome:.completedEarly)
    }
    @MainActor func testEditDeleteAndReloadPreserveMapActiveTaskAndIdentity() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("history-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let disk=try PersistenceManager(fileURL:url),r=record(),other=record("保留")
        var world=AchievementAtlas.initial();let aid=try world.recordAchievement("关联成绩")
        world.achievements[0].recordID=r.id
        try disk.save(StoredData(tasks:[FocusTask(title:"正在专注",plannedSeconds:1500)],history:[r,other],pendingExports:[r.id,other.id],achievementAtlas:world))
        let store=try FocusStore(persistence:disk,automaticallyTick:false)
        store.startTask(id:store.tasks[0].id)
        let active=store.activeTask,map=store.achievementAtlas
        try store.editHistory(r.id,title:"修改标题",notes:"粘贴后的复盘\n第二行")
        let edited=try XCTUnwrap(store.history.first)
        XCTAssertEqual(edited.id,r.id);XCTAssertEqual(edited.task.id,r.task.id)
        XCTAssertEqual(edited.startedAt,r.startedAt);XCTAssertEqual(edited.focusedSeconds,r.focusedSeconds)
        XCTAssertEqual(edited.notes,"粘贴后的复盘\n第二行")
        XCTAssertThrowsError(try store.editHistory(r.id,title:"   ",notes:""))
        XCTAssertEqual(try disk.load().history.first,edited)
        try store.deleteHistory([r.id])
        XCTAssertEqual(store.history,[other]);XCTAssertEqual(store.pendingExports,[other.id])
        XCTAssertEqual(store.activeTask,active);XCTAssertEqual(store.appState,.focusing);XCTAssertEqual(store.achievementAtlas,map)
        XCTAssertEqual(store.achievementAtlas.achievements.first{$0.id==aid}?.recordID,r.id)
        let reloaded=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertEqual(reloaded.history,[other]);XCTAssertEqual(reloaded.pendingExports,[other.id]);XCTAssertEqual(reloaded.tasks.first,active)
        try store.deleteHistory(Set(store.history.map(\.id)))
        XCTAssertTrue(try disk.load().history.isEmpty)
    }
    @MainActor func testFailedSaveDoesNotChangeHistoryOrExportQueue() throws {
        let r=record(),disk=HistoryMemory(data:StoredData(history:[r],pendingExports:[r.id],achievementAtlas:.initial()))
        let store=try FocusStore(persistence:disk,automaticallyTick:false)
        disk.fail=true
        XCTAssertThrowsError(try store.editHistory(r.id,title:"修改",notes:"修改"))
        XCTAssertThrowsError(try store.deleteHistory([r.id]))
        XCTAssertEqual(store.history,[r]);XCTAssertEqual(store.pendingExports,[r.id])
    }
    func testMarkdownExportsAllRecordsChronologicallyAndDoesNotLoseMultilineNotes() throws {
        let file=FileManager.default.temporaryDirectory.appendingPathComponent("history-\(UUID()).md")
        defer{try? FileManager.default.removeItem(at:file)}
        let early=record("过去的专注"),late=record("后来的专注",at:Date(timeIntervalSince1970:1800000000))
        try HistoryMarkdown.write([late,early],to:file)
        let text=try String(contentsOf:file,encoding:.utf8)
        XCTAssertTrue(text.hasPrefix("# OneIsle"));XCTAssertTrue(text.contains("第一行<br>第二行"))
        XCTAssertLessThan(try XCTUnwrap(text.range(of:"过去的专注")?.lowerBound),try XCTUnwrap(text.range(of:"后来的专注")?.lowerBound))
        XCTAssertEqual(text.components(separatedBy:"- status::").count-1,2)
        XCTAssertThrowsError(try HistoryMarkdown.write([early],to:file.appendingPathComponent("invalid.md")))
    }
    @MainActor func testConfiguredLocalVaultExportsPastAndNewRecordsWithoutDuplicates() throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("history-vault-\(UUID())")
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer{try? FileManager.default.removeItem(at:root)}
        var prefs=AtlasPreferences();prefs.vaultBookmark=try root.bookmarkData(options:.withSecurityScope,includingResourceValuesForKeys:nil,relativeTo:nil)
        let old=record("过去记录"),disk=try PersistenceManager(fileURL:root.appendingPathComponent("data.json"))
        try disk.save(StoredData(history:[old],atlas:prefs,achievementAtlas:.initial()))
        let store=try FocusStore(persistence:disk,exporter:ObsidianExporter(),automaticallyTick:false)
        try store.exportHistoryToObsidian();try store.exportHistoryToObsidian()
        XCTAssertNil(store.inlineMessage);XCTAssertTrue(store.pendingExports.isEmpty)
        try store.addTask(title:"新的专注",plannedSeconds:60);store.startTask(id:store.tasks[0].id)
        store.interruptForFeedback();try store.archive(tags:[],notes:"新复盘")
        let text=try String(contentsOf:root.appendingPathComponent("OneThing/FocusLog.md"),encoding:.utf8)
        XCTAssertEqual(text.components(separatedBy:"<!-- one-thing:").count-1,2)
        XCTAssertTrue(text.contains("过去记录"));XCTAssertTrue(text.contains("新复盘"))
        let restored=try FocusStore(persistence:disk,exporter:ObsidianExporter(),automaticallyTick:false)
        XCTAssertEqual(restored.atlas,prefs)
        var disconnected=prefs;disconnected.vaultBookmark=nil;try restored.saveAtlasPreferences(disconnected)
        XCTAssertThrowsError(try restored.exportHistoryToObsidian())
    }
    @MainActor func testFailedObsidianWriteCanBeRetriedAfterReload() throws {
        var prefs=AtlasPreferences();prefs.vaultBookmark=Data([1])
        let r=record(),disk=HistoryMemory(data:StoredData(history:[r],atlas:prefs,achievementAtlas:.initial())),exporter=HistoryExporter()
        let store=try FocusStore(persistence:disk,exporter:exporter,automaticallyTick:false)
        try store.exportHistoryToObsidian()
        XCTAssertEqual(store.pendingExports,[r.id]);XCTAssertNotNil(store.inlineMessage)
        exporter.fail=false
        let restored=try FocusStore(persistence:disk,exporter:exporter,automaticallyTick:false)
        restored.retryExports()
        XCTAssertTrue(restored.pendingExports.isEmpty);XCTAssertEqual(exporter.written,[r.id])
    }
    @MainActor func testNativeReviewInputHasNoGutterAndSupportsPaste() async throws {
        _ = NSApplication.shared
        var value="原来的复盘",focused=true
        let host=NSHostingView(rootView:PlainTextEditor(text:Binding(get:{value},set:{value=$0}),isFocused:Binding(get:{focused},set:{focused=$0}),label:"复盘内容").frame(width:300,height:66))
        let window=NSWindow(contentRect:NSRect(x:-3000,y:0,width:300,height:66),styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false;window.contentView=host;window.orderFront(nil)
        defer{window.close()}
        try await Task.sleep(for:.milliseconds(300));host.layoutSubtreeIfNeeded()
        func find(_ v:NSView)->NSScrollView? {if let s=v as? NSScrollView{return s};return v.subviews.compactMap{find($0)}.first}
        let scroll=try XCTUnwrap(find(host)),input=try XCTUnwrap(scroll.documentView as? NSTextView)
        XCTAssertFalse(scroll.hasVerticalScroller);XCTAssertFalse(scroll.hasHorizontalScroller)
        XCTAssertEqual(scroll.contentSize.width,scroll.bounds.width,accuracy:1)
        XCTAssertEqual(input.string,"原来的复盘")
        window.makeFirstResponder(input);input.selectAll(nil)
        let pasteboard=NSPasteboard(name:NSPasteboard.Name("history-input-\(UUID())"));defer{pasteboard.releaseGlobally()}
        pasteboard.setString("粘贴内容\n第二行",forType:.string)
        XCTAssertTrue(input.readSelection(from:pasteboard));input.didChangeText()
        XCTAssertEqual(value,"粘贴内容\n第二行")
        XCTAssertEqual(window.firstResponder,input)
    }
}
private final class HistoryMemory:PersistenceProtocol {
    var data:StoredData;var fail=false
    init(data:StoredData){self.data=data}
    func load()throws->StoredData{data}
    func save(_ value:StoredData)throws{if fail{throw CocoaError(.fileWriteNoPermission)};data=value}
}
private final class HistoryExporter:ObsidianExporting {
    var fail=true;var written:[UUID]=[]
    func append(_ record:FocusRecord,preferences:AtlasPreferences)throws{if fail{throw CocoaError(.fileWriteNoPermission)};written.append(record.id)}
}
