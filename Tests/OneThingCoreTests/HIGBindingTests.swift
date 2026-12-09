import XCTest
import SwiftUI
@testable import OneThingCore

final class HIGBindingTests:XCTestCase {
    @MainActor func testCompletionUsesExactBoundMilestoneAfterBrowsingAnotherDomain() throws {
        let persistence=HIGMemoryStore(),store=try FocusStore(persistence:persistence,automaticallyTick:false)
        let d=store.achievementAtlas.domains[0],other=store.achievementAtlas.domains[1]
        try store.updateAchievementAtlas{w in
            w.addMilestone(title:"A",steps:10,kind:.watchtower,at:d.center,domain:d)
            w.addMilestone(title:"B",steps:2,kind:.academyHall,at:d.center,domain:d)
        }
        let target=store.achievementAtlas.milestones[1].id
        try store.addTask(title:"绑定 B",plannedSeconds:1500,domainID:d.id,milestoneID:target)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id))
        try store.updateAchievementAtlas{$0.activeDomainID=other.id}
        store.interruptForFeedback()
        XCTAssertTrue(store.history.isEmpty);XCTAssertTrue(store.achievementAtlas.achievements.isEmpty)
        try store.archive(tags:[],notes:"实际复盘")
        XCTAssertEqual(store.achievementAtlas.achievements.first?.domainID,d.id)
        XCTAssertEqual(store.achievementAtlas.milestones[0].completedSteps,0)
        XCTAssertEqual(store.achievementAtlas.milestones[1].completedSteps,1)
        XCTAssertEqual(store.history.first?.milestoneTitle,"B")
        XCTAssertEqual(store.history.first?.domainTitle,d.name)
        let restored=try FocusStore(persistence:persistence,automaticallyTick:false)
        XCTAssertEqual(restored.history,store.history);XCTAssertEqual(restored.achievementAtlas,store.achievementAtlas)
    }
    @MainActor func testUnboundFocusCreatesPendingAchievementAndInterruptionDoesNot() throws {
        let store=try FocusStore(persistence:HIGMemoryStore(),automaticallyTick:false)
        try store.addTask(title:"自由专注",plannedSeconds:60)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id));try store.completeAndPlant()
        XCTAssertEqual(store.history.count,1);XCTAssertEqual(store.achievementAtlas.pendingAchievements.count,1)
        let d=store.achievementAtlas.activeDomain
        try store.addTask(title:"保留绑定",plannedSeconds:60,domainID:d.id)
        let task=store.tasks[0];XCTAssertTrue(store.startTask(id:task.id))
        store.interruptTask();try store.archive(tags:[],notes:"临时中断")
        XCTAssertEqual(store.tasks.first,task);XCTAssertEqual(store.achievementAtlas.pendingAchievements.count,1)
        XCTAssertNil(store.history.first?.achievementTitle)
    }
    @MainActor func testInvalidCrossDomainBindingIsRejectedAndReplacementKeepsBinding() throws {
        let store=try FocusStore(persistence:HIGMemoryStore(),automaticallyTick:false)
        let d=store.achievementAtlas.domains[0],other=store.achievementAtlas.domains[1]
        try store.updateAchievementAtlas{$0.addMilestone(title:"A",steps:1,kind:.watchtower,at:d.center,domain:d)}
        let m=store.achievementAtlas.milestones[0].id
        XCTAssertThrowsError(try store.addTask(title:"错误绑定",plannedSeconds:60,domainID:other.id,milestoneID:m))
        try store.addTask(title:"A",plannedSeconds:60,domainID:d.id,milestoneID:m)
        let a=store.tasks[0];XCTAssertTrue(store.startTask(id:a.id))
        try store.addTask(title:"B",plannedSeconds:60,domainID:other.id)
        try store.replaceActiveTask(id:store.tasks[0].id)
        XCTAssertEqual(store.tasks.first,a);XCTAssertEqual(store.activeTask?.domainID,other.id)
        XCTAssertEqual(store.achievementAtlas.activeDomainID,other.id)
    }
    @MainActor func testPenTreesHaveDistinctSilhouettesAndHallHasAnEntranceWing() throws {
        _ = NSApplication.shared
        func ink(_ pine:Bool) throws -> Int {
            let view=Canvas {c,_ in ReferenceTreeArt.draw(at:CGPoint(x:60,y:110),pine:pine,night:false,context:&c)}.frame(width:120,height:120)
            let image=try XCTUnwrap(ImageRenderer(content:view).cgImage)
            let data=try XCTUnwrap(image.dataProvider?.data)
            let bytes=CFDataGetBytePtr(data)!
            return (0..<CFDataGetLength(data)).filter{bytes[$0]>0}.count
        }
        try XCTAssertGreaterThan(ink(true),100);try XCTAssertGreaterThan(ink(false),100)
        let hall=try XCTUnwrap(LittleCityArt.meshes["hall"]),house=try XCTUnwrap(LittleCityArt.meshes["longhouse"])
        XCTAssertGreaterThan(hall.position.count,house.position.count)
        XCTAssertGreaterThan(stride(from:1,to:hall.position.count,by:3).map{hall.position[$0]}.max()!,stride(from:1,to:house.position.count,by:3).map{house.position[$0]}.max()!)
        for name in ["barn","lighthouse"] {XCTAssertNotNil(LittleCityArt.meshes[name],name)}
    }
    @MainActor func testMenuBarCatSaucerRendersAtNativeIconSize() throws {
        _ = NSApplication.shared
        let renderer=ImageRenderer(content:CatSaucerView(state:.focusing,fixedTime:1,renderScale:24/60.0))
        renderer.scale=2
        let image=try XCTUnwrap(renderer.cgImage)
        XCTAssertEqual(image.width,38)
        XCTAssertGreaterThanOrEqual(image.height,36)
        let data=try XCTUnwrap(image.dataProvider?.data)
        let bytes=CFDataGetBytePtr(data)!
        XCTAssertTrue((0..<CFDataGetLength(data)).contains{bytes[$0]>0})
    }
    func testLegacyTasksDecodeAndCameraMatchesReferenceLimits() throws {
        let task=FocusTask(title:"旧任务",plannedSeconds:60)
        let loaded=try JSONDecoder().decode(FocusTask.self,from:JSONEncoder().encode(task))
        XCTAssertNil(loaded.domainID);XCTAssertNil(loaded.milestoneID)
        var camera=AtlasCamera();let size=CGSize(width:880,height:560)
        camera.zoom(by:100,anchor:.zero,size:size);XCTAssertEqual(camera.zoom,3)
        camera.zoom(by:0.001,anchor:.zero,size:size);XCTAssertEqual(camera.zoom,0.48)
    }
}
private final class HIGMemoryStore:PersistenceProtocol {
    var data=StoredData()
    func load() throws -> StoredData {data}
    func save(_ data:StoredData) throws {self.data=data}
}
