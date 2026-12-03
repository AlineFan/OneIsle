import XCTest
@testable import OneThingCore

final class AtlasAchievementActionTests:XCTestCase {
    func testDescriptionRequiredPlacementConsumesExactlyOneAchievementAndPersists() throws {
        var w=AchievementAtlas.initial()
        XCTAssertThrowsError(try w.recordAchievement("  \n"));XCTAssertTrue(w.achievements.isEmpty)
        let id=try w.recordAchievement("完成第一个可用原型")
        XCTAssertEqual(w.pendingAchievements.count,1)
        XCTAssertNil(w.hit(w.achievements[0].position,zoom:1))
        let point=try freePoint(w)
        XCTAssertThrowsError(try w.placeAchievement(id,description:" ",kind:.cottage,roof:0xC4523A,rotation:0,at:point))
        XCTAssertThrowsError(try w.placeAchievement(id,description:"成果",kind:.cottage,roof:0xC4523A,rotation:0,at:AtlasPoint(x:9000,y:9000)))
        XCTAssertEqual(w.pendingAchievements.count,1)
        try w.placeAchievement(id,description:"完成了原型并验证计时流程",kind:.academyHall,roof:0x46769B,rotation:1,at:point)
        XCTAssertTrue(w.pendingAchievements.isEmpty)
        XCTAssertEqual(w.achievements[0].rotation,1)
        let before=w
        XCTAssertThrowsError(try w.placeAchievement(id,description:"不能复制",kind:.pineTree,roof:0,rotation:0,at:point))
        XCTAssertEqual(w,before)
        let loaded=try JSONDecoder().decode(AchievementAtlas.self,from:JSONEncoder().encode(w))
        XCTAssertEqual(loaded,w);XCTAssertTrue(loaded.pendingAchievements.isEmpty)
        XCTAssertEqual(w.description(for:AtlasEntity(kind:.achievement,id:id))?.text,"完成了原型并验证计时流程")
    }
    func testCollisionKeepsCreditAndHitTestsIncludeTreesAtOverviewZoom() throws {
        var w=AchievementAtlas.initial();let point=try freePoint(w)
        let first=try w.recordAchievement("第一次成果")
        try w.placeAchievement(first,description:"写完章节",kind:.pineTree,roof:0x7FA372,rotation:0,at:point)
        let second=try w.recordAchievement("第二次成果")
        XCTAssertThrowsError(try w.placeAchievement(second,description:"写完另一章",kind:.oakTree,roof:0,rotation:0,at:point))
        XCTAssertEqual(w.pendingAchievements.map(\.id),[second])
        for zoom in [0.48,1,3.0] {XCTAssertEqual(w.hit(AtlasPoint(x:point.x,y:point.y-13),zoom:zoom),AtlasEntity(kind:.achievement,id:first))}
    }
    func testDeletionRemovesOwnedMapEntitiesAndChangesOriginalTerrainMembership() throws {
        var w=AchievementAtlas.initial();let d=w.activeDomain
        let milestone=w.addMilestone(title:"阶段目标",steps:5,kind:.pineTree,at:d.center,domain:d)
        _=try w.recordAchievement("待放置成绩")
        w.cityPieces=[w.cityDraft(kind:.tree,at:d.center,rotation:0,roof:0)]
        let other=w.domains[1];_ = w.addMilestone(title:"保留",steps:10,kind:.pineTree,at:other.center,domain:other)
        w.activeDomainID=d.id
        XCTAssertTrue(w.visibleOriginalShores.contains(0))
        try w.deleteDomain(d.id)
        XCTAssertFalse(w.visibleOriginalShores.contains(0));XCTAssertTrue(w.visibleOriginalShores.contains(2))
        XCTAssertFalse(w.links.contains{$0.from==d.id || $0.to==d.id})
        XCTAssertFalse(w.milestones.contains{$0.id==milestone});XCTAssertEqual(w.milestones.count,1)
        XCTAssertTrue(w.achievements.isEmpty);XCTAssertTrue(w.cityPieces.isEmpty)
        XCTAssertNotEqual(w.activeDomainID,d.id)
        try w.deleteDomain(w.activeDomainID)
        let last=w;XCTAssertThrowsError(try w.deleteDomain(w.activeDomainID));XCTAssertEqual(w,last)
        let added=w.expand(name:"再次开拓",accent:0x7FA372)
        XCTAssertNil(added.originalShore);XCTAssertEqual(w.domains.count,2)
    }
    @MainActor func testDeleteDomainDetachesActiveAndQueuedTasksPreservesHistoryAndRollsBackOnFailure() throws {
        let p=ActionPersistence(),store=try FocusStore(persistence:p,automaticallyTick:false)
        let d=store.achievementAtlas.activeDomain
        try store.updateAchievementAtlas{$0.addMilestone(title:"目标",steps:5,kind:.pineTree,at:d.center,domain:d)}
        let m=store.achievementAtlas.milestones[0].id
        try store.addTask(title:"已经完成",plannedSeconds:60,domainID:d.id,milestoneID:m)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id));try store.completeAndPlant()
        let history=store.history
        try store.addTask(title:"正在专注",plannedSeconds:60,domainID:d.id,milestoneID:m)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id))
        try store.addTask(title:"待办",plannedSeconds:60,domainID:d.id,milestoneID:m)
        let world=store.achievementAtlas,current=store.activeTask,queue=store.tasks
        p.fail=true;XCTAssertThrowsError(try store.deleteAtlasDomain(d.id))
        XCTAssertEqual(store.achievementAtlas,world);XCTAssertEqual(store.activeTask,current);XCTAssertEqual(store.tasks,queue)
        p.fail=false;try store.deleteAtlasDomain(d.id)
        XCTAssertEqual(store.history,history);XCTAssertEqual(store.appState,.focusing)
        XCTAssertNil(store.activeTask?.domainID);XCTAssertNil(store.activeTask?.milestoneID);XCTAssertNil(store.tasks[0].domainID)
        let restored=try FocusStore(persistence:p,automaticallyTick:false)
        XCTAssertEqual(restored.achievementAtlas,store.achievementAtlas);XCTAssertEqual(restored.history,history)
        XCTAssertTrue(restored.tasks.allSatisfy{$0.domainID==nil && $0.milestoneID==nil})
    }
    @MainActor func testCompletedFocusCreatesOnePendingCreditWithoutPreplacingAndCancelDoesNotLoseIt() throws {
        let p=ActionPersistence(),store=try FocusStore(persistence:p,automaticallyTick:false)
        XCTAssertTrue(store.achievementAtlas.cityPieces.isEmpty)
        try store.addTask(title:"完成验证",plannedSeconds:60)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id));store.interruptForFeedback();try store.archive(tags:[],notes:"验证完毕")
        XCTAssertEqual(store.achievementAtlas.pendingAchievements.count,1)
        XCTAssertTrue(store.achievementAtlas.achievements.filter(\.isPlaced).isEmpty)
        let reloaded=try FocusStore(persistence:p,automaticallyTick:false)
        XCTAssertEqual(reloaded.achievementAtlas.pendingAchievements[0].note,"验证完毕")
    }
    func testLegacyAchievementsStayPlacedWhenNewFieldsAreMissing() throws {
        var w=AchievementAtlas.initial();let d=w.activeDomain
        w.plant(title:"旧成绩",note:"旧描述",kind:.oakTree,at:d.center,domain:d)
        let loaded=try JSONDecoder().decode(AchievementAtlas.self,from:JSONEncoder().encode(w))
        XCTAssertTrue(loaded.achievements[0].isPlaced);XCTAssertTrue(loaded.pendingAchievements.isEmpty)
    }
    @MainActor func testRenamePersistsWithoutChangingRelatedDataAndRollsBackOnFailure() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("rename-\(UUID()).json")
        defer {try? FileManager.default.removeItem(at:url)}
        let disk=try PersistenceManager(fileURL:url),store=try FocusStore(persistence:disk,automaticallyTick:false)
        let d=store.achievementAtlas.domains[1]
        try store.updateAchievementAtlas{w in
            w.addMilestone(title:"保留里程碑",steps:10,kind:.pineTree,at:d.center,domain:d)
            w.plant(title:"保留成绩",note:"记录",kind:.oakTree,at:d.center,domain:d)
        }
        try store.addTask(title:"保留绑定",plannedSeconds:60,domainID:d.id,milestoneID:store.achievementAtlas.milestones[0].id)
        let before=store.achievementAtlas,tasks=store.tasks
        try store.updateAchievementAtlas{try $0.renameDomain(d.id,to:"  学习与创作 🌱 \n")}
        var expected=before;expected.domains[1].name="学习与创作 🌱"
        XCTAssertEqual(store.achievementAtlas,expected);XCTAssertEqual(store.tasks,tasks)
        let restored=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertEqual(restored.achievementAtlas,expected);XCTAssertEqual(restored.tasks,tasks)
        let failing=ActionPersistence();failing.data=try disk.load()
        let isolated=try FocusStore(persistence:failing,automaticallyTick:false);failing.fail=true
        XCTAssertThrowsError(try isolated.updateAchievementAtlas{try $0.renameDomain(d.id,to:"保存失败")})
        XCTAssertEqual(isolated.achievementAtlas,expected)
    }
    func testRenameRejectsBlankNamesAndMissingDomainsWithoutMutation() throws {
        var w=AchievementAtlas.initial();let before=w
        XCTAssertThrowsError(try w.renameDomain(w.activeDomainID,to:" \n\t"))
        XCTAssertThrowsError(try w.renameDomain(UUID(),to:"不存在的领地"))
        XCTAssertEqual(w,before)
    }
    private func freePoint(_ w:AchievementAtlas)throws->AtlasPoint {
        for x in stride(from:-400.0,through:400,by:20) {for y in stride(from:-200.0,through:200,by:20){let p=AtlasPoint(x:x,y:y);if w.achievementPlacementIssue(at:p,kind:.academyHall)==nil{return p}}}
        throw AtlasActionError.water
    }
}
private final class ActionPersistence:PersistenceProtocol {
    var data=StoredData(),fail=false
    func load() throws -> StoredData {data}
    func save(_ data:StoredData) throws {if fail {throw CocoaError(.fileWriteNoPermission)};self.data=data}
}
