import XCTest
@testable import OneThingCore

final class AtlasCityTests:XCTestCase {
    func testLegacyWorldLoadsWithoutCityAndGeometryResourcesAreComplete() throws {
        let world=AchievementAtlas.initial()
        var object=try XCTUnwrap(JSONSerialization.jsonObject(with:JSONEncoder().encode(world)) as? [String:Any])
        object.removeValue(forKey:"city")
        let loaded=try JSONDecoder().decode(AchievementAtlas.self,from:JSONSerialization.data(withJSONObject:object))
        XCTAssertTrue(loaded.cityPieces.isEmpty)
        for key in ["cottage","townhouse","tallhouse","hall","tower","saucer","dome","cat","lights0","lights1"] {
            let m=try XCTUnwrap(LittleCityArt.meshes[key])
            XCTAssertGreaterThan(m.position.count,300)
            XCTAssertEqual(m.position.count,m.normal.count);XCTAssertEqual(m.position.count,m.color.count)
            XCTAssertEqual(m.position.count,m.pattern.count*3)
            XCTAssertTrue(m.position.allSatisfy(\.isFinite))
        }
    }
    func testPlacementStackingWaterAndOverlapProtection() throws {
        var world=AchievementAtlas.initial()
        let p=try freePiece(world,kind:.house)
        try world.placeCity(p);try world.placeCity(p);try world.placeCity(p)
        XCTAssertEqual(world.cityPieces.count,1);XCTAssertEqual(world.cityPieces[0].floors,3)
        XCTAssertThrowsError(try world.placeCity(p));XCTAssertEqual(world.cityPieces[0].floors,3)
        var other=p;other.kind = .tower
        XCTAssertThrowsError(try world.placeCity(other))
        let water=world.cityDraft(kind:.house,at:AtlasPoint(x:9000,y:9000),rotation:0,roof:0x6D8CCF)
        XCTAssertThrowsError(try world.placeCity(water))
        world.eraseCity(at:p.position);XCTAssertTrue(world.cityPieces.isEmpty)
    }
    func testRotatedHallReservesItsWholeFootprintAndErasesFromEitherCell() throws {
        var world=AchievementAtlas.initial()
        var p=try freePiece(world,kind:.hall)
        p.rotation=1
        XCTAssertEqual(p.width,1);XCTAssertEqual(p.depth,2)
        try world.placeCity(p)
        var overlap=p;overlap.kind = .tree;overlap.row+=1
        XCTAssertThrowsError(try world.placeCity(overlap))
        world.eraseCity(at:AtlasCity.point(Double(p.column)+0.5,Double(p.row)+1.5))
        XCTAssertTrue(world.cityPieces.isEmpty)
    }
    func testGrowthPreservesAchievementsAndExistingCityAndRoundTrips() throws {
        var world=AchievementAtlas.initial(),domain=world.activeDomain
        let p=try freePiece(world,kind:.house);try world.placeCity(p)
        world.plant(title:"真实成绩",note:"不能覆盖",kind:.oakTree,at:domain.center,domain:domain)
        let achievements=world.achievements,domains=world.domains
        XCTAssertGreaterThan(try world.growTown(in:domain),2)
        XCTAssertEqual(world.achievements,achievements);XCTAssertEqual(world.domains,domains)
        XCTAssertEqual(world.cityPieces.first,p)
        let cells=world.cityPieces.flatMap(\.cells)
        XCTAssertEqual(cells.count,Set(cells).count)
        XCTAssertEqual(try JSONDecoder().decode(AchievementAtlas.self,from:JSONEncoder().encode(world)),world)
        domain=world.domains[1]
        _=try world.growTown(in:domain)
        XCTAssertEqual(world.cityPieces.first,p)
    }
    @MainActor func testUndoSnapshotPreservesNewFocusRecordsAndSurvivesRelaunch() throws {
        let path=FileManager.default.temporaryDirectory.appendingPathComponent("city-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:path)}
        let persistence=try PersistenceManager(fileURL:path),store=try FocusStore(persistence:persistence,automaticallyTick:false)
        let before=store.achievementAtlas.cityPieces,p=try freePiece(store.achievementAtlas,kind:.house)
        try store.updateAchievementAtlas{try $0.placeCity(p)}
        try store.addTask(title:"测试完成",plannedSeconds:60,domainID:store.achievementAtlas.activeDomainID);XCTAssertTrue(store.startTask(id:store.tasks[0].id));try store.completeAndPlant()
        let history=store.history,achievements=store.achievementAtlas.achievements
        try store.updateAchievementAtlas{$0.cityPieces=before}
        XCTAssertEqual(store.history,history);XCTAssertEqual(store.achievementAtlas.achievements,achievements)
        let loaded=try FocusStore(persistence:persistence,automaticallyTick:false)
        XCTAssertEqual(loaded.achievementAtlas,store.achievementAtlas)
    }
    private func freePiece(_ world:AchievementAtlas,kind:CityKind) throws -> CityPiece {
        for x in stride(from:-350.0,through:300,by:24) {for y in stride(from:-150.0,through:150,by:24) {
            let p=world.cityDraft(kind:kind,at:AtlasPoint(x:x,y:y),rotation:0,roof:0x6D8CCF)
            var rotated=p;rotated.rotation=1
            if world.cityIssue(p)==nil && world.cityIssue(rotated)==nil {return p}
        }}
        throw CityPlacementError.noRoom
    }
}
