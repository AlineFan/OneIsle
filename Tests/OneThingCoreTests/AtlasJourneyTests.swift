import XCTest
@testable import OneThingCore

final class AtlasJourneyTests:XCTestCase {
    func testSharedOriginConnectsEveryGoalAndSurvivesDomainDeletionAndReload() throws {
        var w=AchievementAtlas.initial()
        let origin=w.journeyOrigin
        let shore=AtlasGeography.shared.shores[14].map{AtlasPoint(x:($0.x-480)*1.3,y:($0.y-300)*1.3)}
        XCTAssertTrue(AtlasDomainGeometry.contains(origin,in:shore))
        XCTAssertFalse(w.domains.contains{AtlasDomainGeometry.contains(origin,in:$0.outline)})
        let added=w.expand(name:"新领域",accent:0x7FA372)
        XCTAssertTrue(w.milestones.isEmpty)
        for d in w.domains {
            w.addMilestone(title:d.name,steps:8,kind:.pineTree,at:d.center,domain:d,completed:2)
            w.addMilestone(title:"第二目标",steps:4,kind:.oakTree,at:AtlasPoint(x:d.center.x+30,y:d.center.y),domain:d)
        }
        for m in w.milestones {
            XCTAssertEqual(m.route.samples.first,origin)
            XCTAssertLessThan(m.route.samples.last!.distance(to:m.position),0.00001)
            XCTAssertLessThan(m.route.point(at:0.5).distance(to:.mix(origin,m.position,0.5)),0.00001)
        }
        try w.renameDomain(added.id,to:"学习")
        try w.deleteDomain(w.domains[0].id)
        XCTAssertEqual(w.journeyOrigin,origin)
        XCTAssertTrue(w.milestones.allSatisfy{$0.route.samples.first==origin})
        let restored=try JSONDecoder().decode(AchievementAtlas.self,from:JSONEncoder().encode(w))
        XCTAssertEqual(restored,w);XCTAssertEqual(restored.journeyOrigin,origin)
        XCTAssertTrue(restored.visibleOriginalShores.contains(14))
    }

    func testMigrationOnlyRemovesUnusedFactoryGoalsAndIsIdempotent() throws {
        var w=AchievementAtlas.initial()
        let unused=starter(&w,name:"未使用"),progressed=starter(&w,name:"已有进度",completed:3),bound=starter(&w,name:"已绑定")
        let d=w.activeDomain
        let custom=w.addMilestone(title:"我的启程点",steps:10,kind:.watchtower,at:d.center,domain:d)
        try w.renameDomain(w.milestones.first{$0.id==unused}!.domainID,to:"改名后")
        let pending=try w.recordAchievement("保留真实成绩")
        w.journeyVersion=nil
        for i in w.milestones.indices {w.milestones[i].route=AtlasRoute(samples:[w.milestones[i].position])}
        // Decode with the new optional field absent, as in an old application save.
        var old=try JSONSerialization.jsonObject(with:JSONEncoder().encode(w)) as! [String:Any]
        old.removeValue(forKey:"journeyVersion")
        w=try JSONDecoder().decode(AchievementAtlas.self,from:JSONSerialization.data(withJSONObject:old))
        w.migrateJourney(preserving:[bound])
        XCTAssertFalse(w.milestones.contains{$0.id==unused})
        XCTAssertEqual(w.milestones.first{$0.id==progressed}?.completedSteps,3)
        XCTAssertEqual(w.milestones.first{$0.id==progressed}?.title,"已有进度目标")
        XCTAssertEqual(w.milestones.first{$0.id==bound}?.title,"已绑定目标")
        XCTAssertEqual(w.milestones.first{$0.id==custom}?.title,"我的启程点")
        XCTAssertEqual(w.pendingAchievements.map(\.id),[pending])
        XCTAssertTrue(w.milestones.allSatisfy{$0.route.samples.first==w.journeyOrigin})
        let before=w;w.migrateJourney(preserving:[]);XCTAssertEqual(w,before)
    }

    @MainActor func testStoreMigrationPreservesTaskBindingsAndPersistsOnDisk() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("journey-\(UUID()).json")
        defer {try? FileManager.default.removeItem(at:url)}
        let disk=try PersistenceManager(fileURL:url)
        var w=AchievementAtlas.initial()
        let unused=starter(&w,name:"空白"),bound=starter(&w,name:"学习")
        var task=FocusTask(title:"继续专注",plannedSeconds:60)
        task.domainID=w.activeDomainID;task.milestoneID=bound
        w.journeyVersion=nil
        try disk.save(StoredData(tasks:[task],achievementAtlas:w))
        let store=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertEqual(store.tasks,[task])
        XCTAssertFalse(store.achievementAtlas.milestones.contains{$0.id==unused})
        XCTAssertTrue(store.achievementAtlas.milestones.contains{$0.id==bound})
        XCTAssertEqual(try disk.load().achievementAtlas,store.achievementAtlas)
        let again=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertEqual(again.achievementAtlas,store.achievementAtlas)
        XCTAssertTrue(store.startTask(id:task.id));try store.completeAndPlant()
        XCTAssertEqual(store.achievementAtlas.milestones.first{$0.id==bound}?.completedSteps,1)
        XCTAssertEqual(store.achievementAtlas.pendingAchievements.count,1)
    }

    @MainActor func testMigrationSaveFailureLeavesStoredDataIntact() throws {
        let p=JourneyPersistence()
        var w=AchievementAtlas.initial();_=starter(&w,name:"不能丢失");w.journeyVersion=nil
        p.data=StoredData(achievementAtlas:w)
        let before=p.data
        XCTAssertThrowsError(try FocusStore(persistence:p,automaticallyTick:false))
        XCTAssertEqual(p.data,before)
    }

    private func starter(_ w:inout AchievementAtlas,name:String,completed:Int=0)->UUID {
        let d=w.expand(name:name,accent:0x7FA372)
        return w.addMilestone(title:"\(d.name)启程点",steps:10,kind:.watchtower,
            at:AtlasPoint(x:d.center.x-d.radiusX*0.28,y:d.center.y+d.radiusY*0.12),domain:d,completed:completed)
    }
}
private final class JourneyPersistence:PersistenceProtocol {
    var data=StoredData()
    func load() throws -> StoredData {data}
    func save(_ data:StoredData) throws {throw CocoaError(.fileWriteNoPermission)}
}
