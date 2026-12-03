import XCTest
@testable import OneThingCore

final class GoalTowerTests:XCTestCase {
    func testGoalHitIncludesFlagRoofWallsAndBaseAtEveryZoom() {
        var w=AchievementAtlas.initial();let d=w.activeDomain
        let id=w.addMilestone(title:"目标",steps:15,kind:.pineTree,at:d.center,domain:d)
        let p=w.milestones[0].position
        for zoom in [0.48,1.0,3.0] {
            for y in [-56.0,-45,-27,-9,4] {
                XCTAssertEqual(w.hit(AtlasPoint(x:p.x,y:p.y+y),zoom:zoom),AtlasEntity(kind:.milestone,id:id))
            }
            XCTAssertNil(w.hit(AtlasPoint(x:p.x,y:p.y-125),zoom:zoom))
            XCTAssertNil(w.hit(AtlasPoint(x:p.x+55,y:p.y-45),zoom:zoom))
        }
    }
    func testNeighboringGoalDoesNotStealTallTowerHitAndLegacyKindKeepsProgress() throws {
        var w=AchievementAtlas.initial();let d=w.activeDomain
        let id=w.addMilestone(title:"已有目标",steps:15,kind:.oakTree,at:d.center,domain:d,completed:6)
        let p=w.milestones[0].position,route=w.milestones[0].route
        w.addMilestone(title:"邻近目标",steps:10,kind:.pineTree,at:AtlasPoint(x:p.x+35,y:p.y-90),domain:d)
        XCTAssertEqual(w.hit(AtlasPoint(x:p.x,y:p.y-51),zoom:1),AtlasEntity(kind:.milestone,id:id))
        let loaded=try JSONDecoder().decode(AchievementAtlas.self,from:JSONEncoder().encode(w))
        XCTAssertEqual(loaded.milestones[0].id,id);XCTAssertEqual(loaded.milestones[0].position,p)
        XCTAssertEqual(loaded.milestones[0].completedSteps,6);XCTAssertEqual(loaded.milestones[0].route,route)
        XCTAssertEqual(loaded.hit(AtlasPoint(x:p.x,y:p.y-51),zoom:1),AtlasEntity(kind:.milestone,id:id))
    }
}
