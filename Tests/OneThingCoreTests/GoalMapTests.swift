import XCTest
@testable import OneThingCore

final class GoalMapTests:XCTestCase {
    @MainActor func testLegacyDataMigrationCompletionInterruptionReturnAndThemePersistence() throws {
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer{try? FileManager.default.removeItem(at:folder)}
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let url=folder.appendingPathComponent("data.json")
        try Data("{\"tasks\":[],\"history\":[]}".utf8).write(to:url)
        let persistence=try PersistenceManager(fileURL:url)
        var date=Date(timeIntervalSince1970:1000)
        let store=try FocusStore(persistence:persistence,now:{date},playReminder:{},automaticallyTick:false)
        XCTAssertEqual(store.atlas.theme,.day);XCTAssertTrue(store.goals.isEmpty)
        let route=try WindingRouteGenerator().generate(from:AtlasTerrain().origin,to:AtlasPoint(x:800,y:480),seed:4)
        let goal=AtlasGoal(id:UUID(),title:"完成课程",targetSteps:1000,route:route,milestones:AtlasGoal.stages(1000))
        try store.saveGoal(goal)
        try store.addTask(title:"第一课",plannedSeconds:60,goalID:goal.id)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id))
        date.addTimeInterval(12);store.interruptTask()
        XCTAssertEqual(store.feedbackOutcome,.interrupted)
        date.addTimeInterval(100);store.returnFromFeedback()
        XCTAssertEqual(store.appState,.focusing)
        date.addTimeInterval(8);store.refresh();XCTAssertEqual(store.elapsedSeconds,20,accuracy:0.001)
        store.interruptForFeedback();XCTAssertEqual(store.feedbackOutcome,.completedEarly)
        try store.archive(tags:[],notes:"完成")
        XCTAssertEqual(store.goals[0].completedSteps,1)
        XCTAssertEqual(store.history[0].pathProgress!,0.001,accuracy:0.000001)
        XCTAssertEqual(store.history[0].mapPoint,route.point(at:0.001))
        try store.addTask(title:"第二课",plannedSeconds:60,goalID:goal.id)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id));date.addTimeInterval(3);store.interruptTask()
        try store.archive(tags:[],notes:"中断原因")
        XCTAssertEqual(store.goals[0].completedSteps,1);XCTAssertEqual(store.tasks.first?.title,"第二课")
        XCTAssertEqual(store.history[0].outcome,.interrupted)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id));store.interruptTask();store.returnInterruptedToQueue=false
        try store.archive(tags:[],notes:"");XCTAssertTrue(store.tasks.isEmpty)
        var preferences=store.atlas;preferences.theme = .night;try store.saveAtlasPreferences(preferences)
        let restarted=try FocusStore(persistence:persistence,automaticallyTick:false)
        XCTAssertEqual(restarted.atlas.theme,.night);XCTAssertEqual(restarted.goals,store.goals)
        XCTAssertEqual(restarted.history,store.history)
    }
    @MainActor func testEditingGoalKeepsIdentityAndHistoricalCoordinates() throws {
        let persistence=AtlasTestPersistence()
        let store=try FocusStore(persistence:persistence,playReminder:{},automaticallyTick:false)
        let route=AtlasRoute(samples:[AtlasPoint(x:200,y:300),AtlasPoint(x:300,y:300)])
        var goal=AtlasGoal(id:UUID(),title:"第一版",targetSteps:10,route:route,milestones:AtlasGoal.stages(10))
        try store.saveGoal(goal)
        try store.addTask(title:"一步",plannedSeconds:60,goalID:goal.id)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id));store.interruptForFeedback();try store.archive(tags:[],notes:"完成")
        let history=store.history
        goal=store.goals[0];goal.title="第二版";goal.targetSteps=20
        goal.route=AtlasRoute(samples:[AtlasPoint(x:200,y:300),AtlasPoint(x:400,y:300)])
        try store.saveGoal(goal)
        XCTAssertEqual(store.goals.count,1);XCTAssertEqual(store.atlas.selectedGoalID,goal.id)
        XCTAssertEqual(store.goals[0].completedSteps,1);XCTAssertEqual(store.goals[0].progress,0.05)
        XCTAssertEqual(store.history,history)
        XCTAssertEqual(store.history[0].mapPoint,AtlasPoint(x:210,y:300))
        let snapshot=persistence.data
        goal.targetSteps=0;XCTAssertThrowsError(try store.saveGoal(goal))
        XCTAssertEqual(persistence.data.goals,snapshot.goals)
    }
    @MainActor func testExportFailureKeepsLocalArchiveAndRetriesAfterRestart() throws {
        let persistence=AtlasTestPersistence(),exporter=AtlasTestExporter()
        let store=try FocusStore(persistence:persistence,exporter:exporter,playReminder:{},automaticallyTick:false)
        var preferences=store.atlas;preferences.vaultBookmark=Data([1]);try store.saveAtlasPreferences(preferences)
        try store.addTask(title:"导出失败也不能丢记录",plannedSeconds:60)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id));store.interruptForFeedback()
        try store.archive(tags:[],notes:"本地已保存")
        XCTAssertEqual(store.appState,.idle);XCTAssertEqual(store.history.count,1)
        XCTAssertEqual(store.pendingExports,[store.history[0].id]);XCTAssertNotNil(store.inlineMessage)
        let restarted=try FocusStore(persistence:persistence,exporter:exporter,automaticallyTick:false)
        exporter.fails=false;restarted.retryExports()
        XCTAssertTrue(restarted.pendingExports.isEmpty)
        XCTAssertTrue(persistence.data.pendingExports.isEmpty)
        XCTAssertEqual(restarted.history,store.history)
        XCTAssertEqual(exporter.exported,[store.history[0].id])
    }
    func testMilestonesAndThousandFootprintsRemainBounded() {
        for count in [1,2,3,100,500,1000,10000] {
            let stages=AtlasGoal.stages(count)
            XCTAssertEqual(stages.last?.progress,1)
            XCTAssertLessThanOrEqual(stages.count,8)
            XCTAssertEqual(Set(stages.map(\.progress)).count,stages.count)
        }
        let route=AtlasRoute(samples:[AtlasPoint(x:0,y:0),AtlasPoint(x:960,y:0)])
        let records=(1...1000).map{AtlasFootprint(id:UUID(),title:"\($0)",progress:Double($0)/1000,date:Date())}
        let clusters=AtlasFootprint.cluster(records,route:route,zoom:2)
        XCTAssertEqual(clusters.reduce(0){$0+$1.count},1000)
        XCTAssertLessThan(clusters.count,200)
        XCTAssertEqual(clusters.flatMap(\.ids).count,1000)
    }
}

private final class AtlasTestPersistence:PersistenceProtocol {
    var data=StoredData()
    func load() throws -> StoredData {data}
    func save(_ data:StoredData) throws {self.data=data}
}
private final class AtlasTestExporter:ObsidianExporting {
    var fails=true
    var exported:[UUID]=[]
    func append(_ record:FocusRecord,preferences:AtlasPreferences) throws {
        if fails {throw CocoaError(.fileWriteNoPermission)}
        exported.append(record.id)
    }
}
