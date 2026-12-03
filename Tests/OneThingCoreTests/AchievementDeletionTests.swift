import XCTest
@testable import OneThingCore

final class AchievementDeletionTests:XCTestCase {
    func testDeletingPlacedTreeAndBuildingRemovesHitTargetAndFreesLandWithoutRefund() throws {
        for kind:AchievementKind in [.pineTree,.academyHall] {
            var w=AchievementAtlas.initial();let d=w.activeDomain
            let id=w.plant(title:"测试成绩",note:"描述",kind:kind,at:d.center,domain:d)
            let point=w.achievements[0].position
            let pending=try w.recordAchievement("保留的待放置成绩")
            XCTAssertNotNil(w.hit(point,zoom:1))
            XCTAssertNotNil(w.achievementPlacementIssue(at:point,kind:.pineTree))
            try w.deleteAchievement(id)
            XCTAssertNil(w.hit(point,zoom:1));XCTAssertNil(w.achievementPlacementIssue(at:point,kind:.pineTree))
            XCTAssertEqual(w.pendingAchievements.map(\.id),[pending])
            XCTAssertThrowsError(try w.deleteAchievement(id))
        }
    }
    @MainActor func testDeletionPersistsWithoutResurrectingFocusAchievementOrChangingHistoryAndProgress() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("delete-achievement-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let disk=try PersistenceManager(fileURL:url),store=try FocusStore(persistence:disk,automaticallyTick:false)
        let d=store.achievementAtlas.activeDomain
        var goal=UUID()
        try store.updateAchievementAtlas{goal=$0.addMilestone(title:"保留进度",steps:10,kind:.pineTree,at:d.center,domain:d)}
        try store.addTask(title:"真实成绩",plannedSeconds:60,domainID:d.id,milestoneID:goal)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id))
        let id=try XCTUnwrap(store.completeAndPlant())
        let history=store.history,milestones=store.achievementAtlas.milestones,domains=store.achievementAtlas.domains
        XCTAssertEqual(store.achievementAtlas.pendingAchievements.count,1)
        try store.updateAchievementAtlas{try $0.deleteAchievement(id)}
        XCTAssertTrue(store.achievementAtlas.achievements.isEmpty)
        XCTAssertEqual(store.history,history);XCTAssertEqual(store.achievementAtlas.milestones,milestones)
        XCTAssertEqual(store.achievementAtlas.domains,domains)
        let loaded=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertTrue(loaded.achievementAtlas.achievements.isEmpty)
        XCTAssertEqual(loaded.history,history);XCTAssertEqual(loaded.achievementAtlas.milestones[0].completedSteps,1)
        XCTAssertEqual(try disk.load().achievementAtlas,loaded.achievementAtlas)
    }
    @MainActor func testSaveFailureKeepsBothPlacedAndPendingAchievements() throws {
        let p=AchievementDeletePersistence(),store=try FocusStore(persistence:p,automaticallyTick:false)
        let d=store.achievementAtlas.activeDomain
        var placed=UUID(),pending=UUID()
        try store.updateAchievementAtlas{w in
            placed=w.plant(title:"保留建筑",note:"真实记录",kind:.cottage,at:d.center,domain:d)
            pending=try w.recordAchievement("保留待放置成绩")
        }
        let world=store.achievementAtlas,saved=p.data;p.fail=true
        for id in [placed,pending] {XCTAssertThrowsError(try store.updateAchievementAtlas{try $0.deleteAchievement(id)})}
        XCTAssertEqual(store.achievementAtlas,world);XCTAssertEqual(p.data,saved)
        p.fail=false;try store.updateAchievementAtlas{try $0.deleteAchievement(placed)}
        let loaded=try FocusStore(persistence:p,automaticallyTick:false)
        XCTAssertEqual(loaded.achievementAtlas.achievements.map(\.id),[pending])
    }
}
private final class AchievementDeletePersistence:PersistenceProtocol {
    var data=StoredData(),fail=false
    func load() throws -> StoredData {data}
    func save(_ data:StoredData) throws {if fail{throw CocoaError(.fileWriteNoPermission)};self.data=data}
}
