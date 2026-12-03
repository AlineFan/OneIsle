import XCTest
@testable import OneThingCore

final class AchievementAtlasTests:XCTestCase {
    func testExpansionPreservesOldCoordinatesAndCreatesSafeConnectedDomains() throws {
        var world=AchievementAtlas.initial()
        let original=world.domains
        let d=world.activeDomain
        world.plant(title:"真实成果",note:"保留位置",kind:.cottage,at:d.center,domain:d)
        let oldAchievements=world.achievements
        for i in 0..<10 {
            let before=world.domains,links=world.links.count
            let added=world.expand(name:"领域 \(i)",accent:0x7FA372)
            XCTAssertEqual(Array(world.domains.dropLast()),before)
            for old in before {XCTAssertGreaterThan(added.center.distance(to:old.center),max(added.radiusX,added.radiusY)*1.35+max(old.radiusX,old.radiusY)*1.35+64)}
            XCTAssertEqual(world.links.count,links+1)
            XCTAssertTrue(world.links.last!.from==added.id)
            XCTAssertFalse(world.milestones.contains{$0.domainID==added.id})
        }
        XCTAssertEqual(Array(world.domains.prefix(3)),original);XCTAssertEqual(world.achievements,oldAchievements)
        XCTAssertEqual(try JSONDecoder().decode(AchievementAtlas.self,from:JSONEncoder().encode(world)),world)
    }
    func testMilestoneThreeStagesAndAppearanceRoundTrip() throws {
        var world=AchievementAtlas.initial();let domain=world.activeDomain
        let id=world.addMilestone(title:"里程碑",steps:20,kind:.watchtower,at:domain.center,domain:domain)
        XCTAssertEqual(world.milestones[0].stage,.blueprint)
        world.advance(id,by:10);XCTAssertEqual(world.milestones[0].stage,.building)
        XCTAssertEqual(world.milestones[0].progress,0.5)
        world.advance(id,by:100);XCTAssertEqual(world.milestones[0].stage,.done);XCTAssertEqual(world.milestones[0].completedSteps,20)
        world.plant(title:"小屋",note:"复盘",kind:.cottage,at:domain.center,domain:domain)
        world.achievements[0].kind = .academyHall;world.achievements[0].roofColor=0x46769B
        XCTAssertEqual(try JSONDecoder().decode(AchievementAtlas.self,from:JSONEncoder().encode(world)),world)
    }
    func testCameraAnchorRoundTripLODAndCulling() {
        for z in [0.45,0.71,0.72,1.64,1.65,3.2] {
            var camera=AtlasCamera(center:AtlasPoint(x:-624.3,y:930.8),zoom:z)
            let size=CGSize(width:1240,height:800),anchor=CGPoint(x:173.5,y:274.8)
            let point=camera.world(anchor,size:size)
            XCTAssertEqual(camera.screen(point,size:size).x,anchor.x,accuracy:0.001)
            camera.zoom(by:1.32,anchor:anchor,size:size)
            XCTAssertEqual(camera.world(anchor,size:size).x,point.x,accuracy:0.001)
            XCTAssertEqual(camera.world(anchor,size:size).y,point.y,accuracy:0.001)
            XCTAssertTrue(camera.visible(size:size).contains(camera.center.cgPoint))
            XCTAssertFalse(camera.visible(size:size).contains(CGPoint(x:100000,y:100000)))
        }
        XCTAssertEqual(AtlasCamera(zoom:0.71).lod,"远景");XCTAssertEqual(AtlasCamera(zoom:0.72).lod,"中景");XCTAssertEqual(AtlasCamera(zoom:1.65).lod,"近景")
    }
    func testDomainRoutesStayOnLandAndWaterClickSnapsInside() {
        let world=AchievementAtlas.initial()
        for domain in world.domains {
            let a=AtlasDomainGeometry.snap(AtlasPoint(x:domain.center.x-100,y:domain.center.y+30),inside:domain)
            let b=AtlasDomainGeometry.snap(AtlasPoint(x:domain.center.x+90,y:domain.center.y-40),inside:domain)
            let route=AtlasDomainGeometry.route(from:a,to:b,in:domain,seed:78)
            XCTAssertGreaterThan(route.length,a.distance(to:b))
            XCTAssertEqual(route.samples.first,a)
            XCTAssertLessThan(route.samples.last!.distance(to:b),0.001)
            XCTAssertTrue(route.samples.allSatisfy{AtlasDomainGeometry.contains($0,in:domain.outline)})
            let snapped=AtlasDomainGeometry.snap(AtlasPoint(x:2000,y:2000),inside:domain)
            XCTAssertTrue(AtlasDomainGeometry.contains(snapped,in:domain.outline))
        }
    }
    @MainActor func testRealCompletionGrowsOnceInterruptionDoesNotAndRelaunchKeepsWorld() throws {
        let path=FileManager.default.temporaryDirectory.appendingPathComponent("Achievement-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:path)}
        let persistence=try PersistenceManager(fileURL:path)
        var now=Date(timeIntervalSince1970:1000)
        let store=try FocusStore(persistence:persistence,now:{now},playReminder:{},automaticallyTick:false)
        try store.updateAchievementAtlas{world in let d=world.activeDomain;world.addMilestone(title:"测试目标",steps:5,kind:.academyHall,at:d.center,domain:d)}
        try store.addTask(title:"真实专注",plannedSeconds:3600,domainID:store.achievementAtlas.activeDomainID,milestoneID:store.achievementAtlas.milestones[0].id)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id));now.addTimeInterval(2800)
        let id=try store.completeAndPlant()
        XCTAssertNotNil(id);XCTAssertEqual(store.achievementAtlas.achievements.count,1)
        XCTAssertEqual(store.achievementAtlas.achievements[0].kind,.oakTree)
        XCTAssertEqual(store.achievementAtlas.achievements[0].minutes,47)
        XCTAssertEqual(store.achievementAtlas.achievements[0].recordID,store.history[0].id)
        XCTAssertEqual(store.achievementAtlas.milestones[0].completedSteps,1)
        XCTAssertThrowsError(try store.completeAndPlant())
        try store.addTask(title:"中断",plannedSeconds:60);XCTAssertTrue(store.startTask(id:store.tasks[0].id));store.interruptTask();try store.archive(tags:[],notes:"暂停这项")
        XCTAssertEqual(store.achievementAtlas.achievements.count,1)
        let restarted=try FocusStore(persistence:persistence,automaticallyTick:false)
        XCTAssertEqual(restarted.achievementAtlas,store.achievementAtlas)
        XCTAssertEqual(restarted.history,store.history)
    }
    @MainActor func testWorldSaveFailureDoesNotMutateMemoryOrLoseTask() throws {
        let p=FailingWorldPersistence(),store=try FocusStore(persistence:p,playReminder:{},automaticallyTick:false)
        try store.addTask(title:"不能丢",plannedSeconds:60);XCTAssertTrue(store.startTask(id:store.tasks[0].id))
        let before=store.achievementAtlas;p.fail=true
        XCTAssertThrowsError(try store.updateAchievementAtlas{$0.expand(name:"失败的新领域",accent:0x7FA372)})
        XCTAssertEqual(store.achievementAtlas,before)
        XCTAssertThrowsError(try store.completeAndPlant())
        XCTAssertEqual(store.activeTask?.title,"不能丢");XCTAssertEqual(store.achievementAtlas,before)
        XCTAssertTrue(store.history.isEmpty)
    }
}
private final class FailingWorldPersistence:PersistenceProtocol {
    var fail=false
    var data=StoredData()
    func load() throws -> StoredData {data}
    func save(_ data:StoredData) throws {if fail{throw CocoaError(.fileWriteNoPermission)};self.data=data}
}
