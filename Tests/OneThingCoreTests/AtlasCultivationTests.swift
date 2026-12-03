import XCTest
@testable import OneThingCore
final class AtlasCultivationTests:XCTestCase {
    func testDesertGenerationAndPlantsConsumeCredits() throws {
        var w=AchievementAtlas.initial();let d=w.expand(name:"荒漠",accent:0x7FA372)
        XCTAssertEqual(d.desert,true)
        let p=AtlasDomainGeometry.snap(d.center,inside:d)
        let lawn=try w.recordAchievement("第一次绿化")
        try w.placeAchievement(lawn,description:"种草",kind:.grass,roof:0,rotation:0,at:p)
        XCTAssertThrowsError(try w.placeAchievement(lawn,description:"再种",kind:.grass,roof:0,rotation:0,at:p))
        XCTAssertNil(w.achievementPlacementIssue(at:p,kind:.blossom))
        let flower=try w.recordAchievement("第二次绿化")
        try w.placeAchievement(flower,description:"花树",kind:.blossom,roof:0,rotation:0,at:p)
        XCTAssertEqual(w.achievements.count,2)
        XCTAssertEqual(w.hit(p,zoom:1),AtlasEntity(kind:.achievement,id:flower))
        let decoded=try JSONDecoder().decode(AchievementAtlas.self,from:JSONEncoder().encode(w))
        XCTAssertEqual(decoded,w)
        for kind in [AchievementKind.daisy,.poppy,.lavender,.birch,.blossom,.grass] {XCTAssertTrue(kind.isPlant)}
    }
    @MainActor func testIndependentMilestoneCRUDPersistsAndDoesNotAdvanceGoal() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("cultivation-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let disk=try PersistenceManager(fileURL:url),store=try FocusStore(persistence:disk,automaticallyTick:false)
        let d=store.achievementAtlas.activeDomain
        try store.updateAchievementAtlas{try $0.saveCheckpoint(id:nil,title:"首个作品",at:d.center,domainID:d.id)}
        let id=try XCTUnwrap(store.achievementAtlas.checkpoints.first?.id)
        try store.updateAchievementAtlas{w in
            try w.saveCheckpoint(id:id,title:"完成作品",at:d.center,domainID:d.id)
            w.checkpoints[0].completed=true
        }
        XCTAssertTrue(store.achievementAtlas.milestones.isEmpty)
        XCTAssertEqual(store.achievementAtlas.description(for:AtlasEntity(kind:.checkpoint,id:id))?.text,"里程碑 · 已完成")
        let loaded=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertEqual(loaded.achievementAtlas.checkpoints,store.achievementAtlas.checkpoints)
        try loaded.updateAchievementAtlas{$0.checkpoints[0].completed=false}
        try loaded.updateAchievementAtlas{$0.checkpoints.removeAll{$0.id==id}}
        XCTAssertTrue(try disk.load().achievementAtlas!.checkpoints.isEmpty)
        XCTAssertThrowsError(try loaded.updateAchievementAtlas{try $0.saveCheckpoint(id:nil,title:" ",at:d.center,domainID:d.id)})
    }
    func testMillGeometryIncludesSailsAndGoalHasSmallerHitBounds() {
        XCTAssertGreaterThan(LittleCityArt.meshes["mill"]?.position.count ?? 0,6000)
        XCTAssertLessThan(GoalTowerArt.bounds.height,70)
    }
}
