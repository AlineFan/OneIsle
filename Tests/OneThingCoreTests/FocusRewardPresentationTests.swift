import AppKit
import SwiftUI
import XCTest
@testable import OneThingCore

final class FocusRewardPresentationTests:XCTestCase {
    @MainActor func testOnlyManualAchievementsCarryAutomaticOrnamentsAfterReloadAndEdit() throws {
        let file=FileManager.default.temporaryDirectory.appendingPathComponent("reward-origin-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:file)}
        let persistence=try PersistenceManager(fileURL:file)
        let store=try FocusStore(persistence:persistence,automaticallyTick:false)
        var manual:UUID!
        try store.updateAchievementAtlas{manual=try $0.recordAchievement("发布成绩")}
        try store.addTask(title:"专注成果",plannedSeconds:60)
        store.startTask(id:store.tasks[0].id);store.interruptForFeedback();try store.archive(tags:[],notes:"完成")
        let focused=try XCTUnwrap(store.achievementToPresent)
        for id in [manual!,focused] {
            let d=store.achievementAtlas.activeDomain
            let candidates=stride(from:d.bounds.minX,to:d.bounds.maxX,by:40).flatMap{x in stride(from:d.bounds.minY,to:d.bounds.maxY,by:40).map{AtlasPoint(x:x,y:$0)}}
            let point=try XCTUnwrap(candidates.first{store.achievementAtlas.achievementPlacementIssue(at:$0,kind:.cottage)==nil})
            try store.updateAchievementAtlas{try $0.placeAchievement(id,description:"保存说明",kind:id==focused ? .pineTree:.cottage,roof:0,rotation:0,at:point)}
        }
        for edit in [false,true] {
            if edit {try store.updateAchievementAtlas{w in
                for i in w.achievements.indices {w.achievements[i].title="改名";w.achievements[i].kind = .oakTree}
            }}
            let restored=try FocusStore(persistence:persistence,automaticallyTick:false)
            for theme in [AtlasThemeMode.day,.night] {
                let entities=AtlasBridgeWorld(world:restored.achievementAtlas,theme:theme).domains.flatMap(\.entities)
                XCTAssertEqual(entities.first{$0.id==manual.uuidString}?.festive,true)
                XCTAssertEqual(entities.first{$0.id==focused.uuidString}?.festive,false)
            }
            XCTAssertNil(restored.achievementAtlas.achievements.first{$0.id==manual}?.recordID)
            XCTAssertNotNil(restored.achievementAtlas.achievements.first{$0.id==focused}?.recordID)
        }
    }
    @MainActor func testEveryCompletionOpensItsOwnSavedRewardIncludingSkippedReview() throws {
        for seconds in [10.0,60,75] {
            let persistence=RewardMemoryStore()
            var now=Date(timeIntervalSince1970:1000)
            let store=try FocusStore(persistence:persistence,now:{now},automaticallyTick:false)
            try store.updateAchievementAtlas{_ = try $0.recordAchievement("此前待放置")}
            let previous=store.achievementAtlas.pendingAchievements[0].id
            var opens=0
            store.showAtlas={
                opens+=1
                XCTAssertEqual(store.appState,.idle)
                XCTAssertTrue(persistence.data.achievementAtlas!.achievements.contains{$0.id==store.achievementToPresent})
            }
            try store.addTask(title:"本次专注",plannedSeconds:60)
            XCTAssertTrue(store.startTask(id:store.tasks[0].id))
            now+=min(seconds,60);store.refresh()
            if seconds>60 {store.continueOvertime();now+=seconds-60}
            store.interruptForFeedback()
            XCTAssertEqual(opens,0)
            try store.archive(tags:[],notes:seconds==10 ? "":"完成复盘")
            let id=try XCTUnwrap(store.achievementToPresent)
            XCTAssertNotEqual(id,previous);XCTAssertEqual(opens,1)
            XCTAssertEqual(store.achievementAtlas.achievements.first{$0.id==id}?.title,"本次专注")
            XCTAssertThrowsError(try store.archive(tags:[],notes:"重复"))
            XCTAssertEqual(opens,1)
            store.achievementToPresent=nil // Canceling the chooser does not consume the reward.
            let restored=try FocusStore(persistence:persistence,automaticallyTick:false)
            XCTAssertTrue(restored.achievementAtlas.pendingAchievements.contains{$0.id==id})
            restored.requestAchievementPlacement(id)
            XCTAssertEqual(restored.achievementToPresent,id)
        }
    }
    @MainActor func testSaveFailureAndInterruptionNeverOpenRewardChooser() throws {
        let persistence=RewardMemoryStore(),store=try FocusStore(persistence:persistence,automaticallyTick:false)
        var opens=0;store.showAtlas={opens+=1}
        try store.addTask(title:"保存失败",plannedSeconds:60);store.startTask(id:store.tasks[0].id)
        store.interruptForFeedback();persistence.fail=true
        XCTAssertThrowsError(try store.archive(tags:[],notes:"复盘"))
        XCTAssertEqual(store.appState,.feedback);XCTAssertNil(store.achievementToPresent)
        XCTAssertTrue(store.achievementAtlas.pendingAchievements.isEmpty);XCTAssertEqual(opens,0)
        persistence.fail=false;try store.archive(tags:[],notes:"复盘")
        XCTAssertEqual(opens,1);store.achievementToPresent=nil
        try store.addTask(title:"中断",plannedSeconds:60);store.startTask(id:store.tasks[0].id)
        store.interruptTask();try store.archive(tags:[],notes:"")
        XCTAssertEqual(opens,1);XCTAssertNil(store.achievementToPresent)
        XCTAssertEqual(store.achievementAtlas.pendingAchievements.count,1)
    }
    @MainActor func testCelebrationPlacementEditDeleteAndDiskReload() throws {
        let file=FileManager.default.temporaryDirectory.appendingPathComponent("reward-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:file)}
        let persistence=try PersistenceManager(fileURL:file)
        let store=try FocusStore(persistence:persistence,automaticallyTick:false)
        for kind in AchievementKind.allCases.filter({$0.isDecoration || $0 == .mill || $0 == .road}) {
            var id:UUID!
            try store.updateAchievementAtlas{id=try $0.recordAchievement("发布庆典")}
            let d=store.achievementAtlas.activeDomain,point=AtlasDomainGeometry.snap(d.center,inside:d)
            try store.updateAchievementAtlas{try $0.placeAchievement(id,description:"完成第一个版本 🎉",kind:kind,roof:0,rotation:1,at:point)}
            var restored=try FocusStore(persistence:persistence,automaticallyTick:false)
            let placed=try XCTUnwrap(restored.achievementAtlas.achievements.first{$0.id==id})
            XCTAssertEqual(placed.kind,kind);XCTAssertEqual(placed.rotation,1);XCTAssertTrue(placed.isPlaced)
            XCTAssertEqual(restored.achievementAtlas.description(for:AtlasEntity(kind:.achievement,id:id))?.text,"完成第一个版本 🎉")
            XCTAssertTrue(AtlasBridgeWorld(world:restored.achievementAtlas,theme:.day).domains.flatMap(\.entities).contains{$0.id==id.uuidString && $0.asset==kind.rawValue})
            try store.updateAchievementAtlas{w in
                let i=w.achievements.firstIndex{$0.id==id}!
                w.achievements[i].title="新名称";w.achievements[i].note="编辑后的成绩";w.achievements[i].kind = .festivalLights
            }
            restored=try FocusStore(persistence:persistence,automaticallyTick:false)
            XCTAssertEqual(restored.achievementAtlas.achievements.first{$0.id==id}?.note,"编辑后的成绩")
            XCTAssertEqual(restored.achievementAtlas.achievements.first{$0.id==id}?.position,point)
            try store.updateAchievementAtlas{try $0.deleteAchievement(id)}
            restored=try FocusStore(persistence:persistence,automaticallyTick:false)
            XCTAssertFalse(restored.achievementAtlas.achievements.contains{$0.id==id})
        }
    }
    @MainActor func testMapConsumesCompletionRequestAndShowsChooserInBoundDomain() async throws {
        _ = NSApplication.shared
        let store=try FocusStore(persistence:RewardMemoryStore(),automaticallyTick:false)
        let bound=store.achievementAtlas.domains[0],other=store.achievementAtlas.domains[1]
        try store.addTask(title:"完成后选择物件",plannedSeconds:60,domainID:bound.id)
        store.startTask(id:store.tasks[0].id)
        try store.updateAchievementAtlas{$0.activeDomainID=other.id}
        store.interruptForFeedback();try store.archive(tags:[],notes:"本次成果")
        let id=try XCTUnwrap(store.achievementToPresent)
        let hosting=NSHostingView(rootView:MapView(store:store))
        let window=NSWindow(contentRect:NSRect(x:-3000,y:100,width:880,height:560),styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false;window.contentView=hosting;window.orderFront(nil)
        defer{window.close()}
        for _ in 0..<100 {if store.achievementToPresent==nil {break};try await Task.sleep(nanoseconds:100_000_000)}
        XCTAssertNil(store.achievementToPresent);XCTAssertEqual(store.achievementAtlas.activeDomainID,bound.id)
        XCTAssertTrue(store.achievementAtlas.pendingAchievements.contains{$0.id==id})
        try await Task.sleep(nanoseconds:500_000_000)
        // Closing and reopening the existing window must also consume a later completion.
        store.isAtlasPresented=true
        try await Task.sleep(nanoseconds:100_000_000)
        store.isAtlasPresented=false
        try await Task.sleep(nanoseconds:100_000_000)
        try store.addTask(title:"第二次专注",plannedSeconds:60,domainID:bound.id)
        store.startTask(id:store.tasks[0].id);store.interruptForFeedback();try store.archive(tags:[],notes:"第二次成果")
        store.isAtlasPresented=true
        for _ in 0..<100 {if store.achievementToPresent==nil {break};try await Task.sleep(nanoseconds:100_000_000)}
        XCTAssertNil(store.achievementToPresent);XCTAssertEqual(store.achievementAtlas.pendingAchievements.count,2)
        try await Task.sleep(nanoseconds:500_000_000)
        if let output=ProcessInfo.processInfo.environment["REWARD_CAPTURE"],let bitmap=hosting.bitmapImageRepForCachingDisplay(in:hosting.bounds) {
            hosting.cacheDisplay(in:hosting.bounds,to:bitmap)
            try bitmap.representation(using:.png,properties:[:])?.write(to:URL(fileURLWithPath:output))
        }
    }
}
private final class RewardMemoryStore:PersistenceProtocol {
    var data=StoredData(),fail=false
    func load() throws -> StoredData {data}
    func save(_ data:StoredData) throws {if fail {throw CocoaError(.fileWriteNoPermission)};self.data=data}
}
