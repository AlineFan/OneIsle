import XCTest
@testable import OneThingCore

final class AtlasHTMLInteractionTests:XCTestCase {
    func testGoalChipCyclesThroughNoneAndEveryDestination() {
        let route=AtlasRoute(samples:[AtlasTerrain().origin])
        let goals=(0..<3).map{AtlasGoal(id:UUID(),title:"\($0)",targetSteps:100,route:route,milestones:[])}
        XCTAssertNil(AtlasPanelInteraction.nextGoal(after:nil,goals:[]))
        var id:UUID?
        for goal in goals {id=AtlasPanelInteraction.nextGoal(after:id,goals:goals);XCTAssertEqual(id,goal.id)}
        XCTAssertNil(AtlasPanelInteraction.nextGoal(after:id,goals:goals))
        XCTAssertEqual(AtlasPanelInteraction.waystations().map(\.progress),[0.25,0.5,0.75])
        XCTAssertEqual(AtlasPanelInteraction.waystations().map(\.title),["启程驿站","中途营地","冲刺隘口"])
    }
    func testOverviewAndCatCenteredZoomUseTheSameHitCoordinates() {
        let focus=AtlasPoint(x:621.3,y:351.7),size=CGSize(width:860,height:540)
        for zoom in [1.0,2.2] {
            let camera=AtlasViewport(size:size,zoom:zoom,focus:focus)
            for point in [focus,AtlasPoint(x:0,y:0),AtlasPoint(x:960,y:600),AtlasPoint(x:43.21,y:126.8)] {
                let restored=camera.world(camera.screen(point))
                XCTAssertEqual(restored.x,point.x,accuracy:0.001);XCTAssertEqual(restored.y,point.y,accuracy:0.001)
            }
            if zoom>1 {XCTAssertEqual(camera.screen(focus).x,size.width/2,accuracy:0.001);XCTAssertEqual(camera.screen(focus).y,size.height/2,accuracy:0.001)}
        }
        XCTAssertEqual(AtlasViewport.pinLocation(AtlasPoint(x:-100,y:900)),AtlasPoint(x:76.8,y:528))
    }
    @MainActor func testSelectedMapGoalCanChangeDuringFocusAndCompletionCapsAtTarget() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("HIG-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let store=try FocusStore(persistence:PersistenceManager(fileURL:url),playReminder:{},automaticallyTick:false)
        let route=AtlasRoute(samples:[AtlasPoint(x:200,y:300),AtlasPoint(x:300,y:300)])
        let a=AtlasGoal(id:UUID(),title:"A",targetSteps:1,completedSteps:1,route:route,milestones:AtlasPanelInteraction.waystations())
        let b=AtlasGoal(id:UUID(),title:"B",targetSteps:10,route:route,milestones:[])
        try store.saveGoal(a);try store.saveGoal(b)
        try store.addTask(title:"完成 A",plannedSeconds:60,goalID:a.id)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id));XCTAssertEqual(store.atlasGoal?.id,a.id)
        var preferences=store.atlas;preferences.selectedGoalID=b.id;try store.saveAtlasPreferences(preferences)
        XCTAssertEqual(store.atlasGoal?.id,b.id);XCTAssertEqual(store.activeTask?.goalID,a.id)
        store.interruptForFeedback();try store.archive(tags:[],notes:"")
        XCTAssertEqual(store.atlasGoal?.id,a.id);XCTAssertEqual(store.atlasGoal?.completedSteps,1)
        XCTAssertEqual(store.history[0].completedSteps,1)
    }
    func testPinOnDisconnectedIslandFindsReachableShore() throws {
        let terrain=AtlasTerrain(),generator=WindingRouteGenerator()
        let route=try generator.generateReachable(from:terrain.origin,to:AtlasPoint(x:45,y:45),seed:80)
        XCTAssertTrue(route.samples.allSatisfy{terrain.canWalk($0)})
        XCTAssertGreaterThan(route.length,20)
        XCTAssertThrowsError(try generator.generateReachable(from:terrain.origin,to:AtlasPoint(x:-10,y:10),seed:80))
    }
}
