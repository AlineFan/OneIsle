import XCTest
import SwiftUI
@testable import OneThingCore

final class AtlasInteractionRegressionTests:XCTestCase {
    @MainActor func testDomainQueueSwitchKeepsBindingsAndReload() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("queue-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let disk=try PersistenceManager(fileURL:url),store=try FocusStore(persistence:disk,automaticallyTick:false)
        let a=store.achievementAtlas.domains[0],b=store.achievementAtlas.domains[1]
        try store.addTask(title:"共享",plannedSeconds:60)
        let shared=store.tasks[0]
        try store.addTask(title:"A",plannedSeconds:60,domainID:a.id)
        let first=store.tasks.last!
        try store.addTask(title:"B",plannedSeconds:60,domainID:b.id)
        let second=store.tasks.last!
        try store.updateAchievementAtlas{$0.activeDomainID=a.id}
        XCTAssertEqual(Set(store.visibleTasks.map(\.id)),[first.id,shared.id])
        XCTAssertTrue(store.startTask(id:first.id))
        try store.updateAchievementAtlas{$0.activeDomainID=b.id}
        XCTAssertEqual(Set(store.visibleTasks.map(\.id)),[second.id,shared.id])
        XCTAssertEqual(store.activeTask?.id,first.id)
        XCTAssertEqual(store.appState,.focusing)
        try store.completeAndPlant()
        let restored=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertEqual(restored.achievementAtlas.activeDomainID,b.id)
        XCTAssertEqual(Set(restored.visibleTasks.map(\.id)),[second.id,shared.id])
        XCTAssertEqual(restored.tasks,store.tasks)
    }
    @MainActor func testCatAndSeaAtPanelSize() throws {
        _ = NSApplication.shared
        let content=VStack(spacing:16) {
            AtlasTrackView(theme:.day,state:.idle,progress:0).frame(width:334)
            AtlasTrackView(theme:.day,state:.focusing,progress:0.4).frame(width:334)
            AtlasTrackView(theme:.night,state:.focusing,progress:0.4).frame(width:334)
            CatSaucerView(state:.idle,fixedTime:1,renderScale:3)
        }.padding(20).background(Color(red:0.94,green:0.92,blue:0.86))
        let renderer=ImageRenderer(content:content);renderer.scale=2
        let cg=try XCTUnwrap(renderer.cgImage)
        XCTAssertEqual(cg.width,748)
        if let path=ProcessInfo.processInfo.environment["CAT_CAPTURE"] {
            let bitmap=NSBitmapImageRep(cgImage:cg)
            try XCTUnwrap(bitmap.representation(using:.png,properties:[:])).write(to:URL(fileURLWithPath:path))
        }
    }
    @MainActor func testJourneyAnchorMigratesDistantClusterOnceAndPersists() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("anchor-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let disk=try PersistenceManager(fileURL:url)
        var world=AchievementAtlas.initial()
        world.journeyAnchor=nil
        for i in world.domains.indices {
            world.domains[i].center.y+=2200
            world.domains[i].outline=world.domains[i].outline.map{AtlasPoint(x:$0.x,y:$0.y+2200)}
        }
        let d=world.activeDomain
        world.addMilestone(title:"保留目标",steps:8,kind:.watchtower,at:d.center,domain:d)
        let before=world
        try disk.save(StoredData(achievementAtlas:world))
        let store=try FocusStore(persistence:disk,automaticallyTick:false)
        let changed=store.achievementAtlas
        XCTAssertNotEqual(changed.journeyOrigin,before.journeyOrigin)
        XCTAssertEqual(changed.domains,before.domains)
        XCTAssertEqual(changed.milestones.map(\.id),before.milestones.map(\.id))
        XCTAssertEqual(changed.milestones.map(\.position),before.milestones.map(\.position))
        XCTAssertEqual(changed.milestones[0].route.samples.first,changed.journeyOrigin)
        XCTAssertFalse(changed.domains.contains{AtlasDomainGeometry.contains(changed.journeyOrigin,in:$0)})
        XCTAssertLessThan(changed.domains.flatMap(\.outline).map{$0.distance(to:changed.journeyOrigin)}.min()!,200)
        let restored=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertEqual(restored.achievementAtlas,changed)
    }
}
