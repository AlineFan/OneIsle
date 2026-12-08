import XCTest
@testable import OneThingCore

final class AtlasPropTests:XCTestCase {
    private func world()->AchievementAtlas {
        var world=AchievementAtlas.initial()
        let domain=MapDomain(id:UUID(),name:"测试海岸",accent:0x7FA372,center:AtlasPoint(x:0,y:0),radiusX:600,radiusY:600,seed:107,outline:[AtlasPoint(x:-600,y:-600),AtlasPoint(x:600,y:-600),AtlasPoint(x:600,y:600),AtlasPoint(x:-600,y:600)])
        world.domains=[domain];world.activeDomainID=domain.id;world.milestones=[];world.achievements=[];world.checkpoints=[];world.city=[]
        return world
    }
    func testDockUsesCoastalWaterAndOtherPropsStayOnLand() {
        let world=world(),water=AtlasPoint(x:630,y:0),land=AtlasPoint(x:0,y:0)
        XCTAssertNotNil(world.dockDomain(at:water))
        XCTAssertNil(world.achievementPlacementIssue(at:water,kind:.dock))
        XCTAssertNotNil(world.achievementPlacementIssue(at:land,kind:.dock))
        XCTAssertNotNil(world.achievementPlacementIssue(at:AtlasPoint(x:900,y:0),kind:.dock))
        for kind in [AchievementKind.fountain,.stall,.marble] {
            XCTAssertNil(world.achievementPlacementIssue(at:land,kind:kind))
            XCTAssertNotNil(world.achievementPlacementIssue(at:water,kind:kind))
        }
    }
    @MainActor func testPropPlacementEditDeleteAndReloadPreserveSourceAndIdentity() throws {
        let file=FileManager.default.temporaryDirectory.appendingPathComponent("props-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:file)}
        let persistence=try PersistenceManager(fileURL:file)
        try persistence.save(StoredData(achievementAtlas:world()))
        let store=try FocusStore(persistence:persistence,automaticallyTick:false)
        for kind in [AchievementKind.fountain,.stall,.dock,.marble] {
            var id:UUID!
            try store.updateAchievementAtlas{id=try $0.recordAchievement("新成绩")}
            let point=AtlasPoint(x:kind == .dock ? 630:0,y:0)
            try store.updateAchievementAtlas{try $0.placeAchievement(id,description:"完成发布",kind:kind,roof:0,rotation:0,at:point)}
            var restored=try FocusStore(persistence:persistence,automaticallyTick:false)
            let item=try XCTUnwrap(restored.achievementAtlas.achievements.first{$0.id==id})
            XCTAssertEqual(item.position,point);XCTAssertEqual(item.kind,kind)
            XCTAssertNil(item.recordID)
            XCTAssertTrue(AtlasBridgeWorld(world:restored.achievementAtlas,theme:.day).domains.flatMap(\.entities).contains{$0.id==id.uuidString && $0.asset==kind.rawValue && $0.festive})
            if kind == .dock {
                try store.updateAchievementAtlas{w in
                    w.domains[0].outline=[AtlasPoint(x:-600,y:-600),AtlasPoint(x:700,y:-600),AtlasPoint(x:700,y:600),AtlasPoint(x:-600,y:600)]
                }
                XCTAssertNil(store.achievementAtlas.achievementPlacementIssue(at:point,kind:.dock,excluding:id),"An expanded coastline must not prevent editing a saved dock")
            }
            try store.updateAchievementAtlas{w in let index=w.achievements.firstIndex{$0.id==id}!;w.achievements[index].title="更新标题";w.achievements[index].note="更新描述"}
            restored=try FocusStore(persistence:persistence,automaticallyTick:false)
            XCTAssertEqual(restored.achievementAtlas.achievements.first{$0.id==id}?.title,"更新标题")
            XCTAssertEqual(restored.achievementAtlas.achievements.first{$0.id==id}?.position,point)
            try store.updateAchievementAtlas{try $0.deleteAchievement(id)}
            restored=try FocusStore(persistence:persistence,automaticallyTick:false)
            XCTAssertFalse(restored.achievementAtlas.achievements.contains{$0.id==id})
        }
    }
    func testAllNewPropsHaveNativeFallbackGeometry() {
        for name in ["fountain","stall","dock","marble"] {XCTAssertFalse(LittleCityArt.meshes[name]?.position.isEmpty ?? true,name)}
    }
}
