import XCTest
@testable import OneThingCore

final class FocusPlantPolicyTests:XCTestCase {
    private let plants:Set<AchievementKind>=[.pineTree,.oakTree,.birch,.blossom,.grass,.daisy,.poppy,.lavender]
    private func fixture(focus:Bool,kind:AchievementKind = .pineTree,placed:Bool=false)->AchievementAtlas {
        var world=AchievementAtlas.initial()
        let id=try! world.recordAchievement("保留我的记录 🌿")
        let i=world.achievements.firstIndex{$0.id==id}!
        world.achievements[i].recordID=focus ? UUID():nil
        world.achievements[i].kind=kind;world.achievements[i].placed=placed
        // A broad island makes policy tests independent of coast geometry.
        let d=world.activeDomainID
        let di=world.domains.firstIndex{$0.id==d}!
        world.domains[di].outline=[AtlasPoint(x:-500,y:-500),AtlasPoint(x:500,y:-500),AtlasPoint(x:500,y:500),AtlasPoint(x:-500,y:500)]
        world.achievements[i].position=AtlasPoint(x:0,y:0)
        return world
    }
    func testExhaustiveCatalogPolicyAndRejectedEditsAreAtomic() throws {
        XCTAssertEqual(Set(AchievementKind.focusChoices),plants)
        for focus in [false,true] {for kind in AchievementKind.allCases {
            var world=fixture(focus:focus)
            let a=world.achievements[0],before=world
            XCTAssertEqual(a.allows(kind),!focus || plants.contains(kind),kind.rawValue)
            if focus && !plants.contains(kind) {
                XCTAssertThrowsError(try world.placeAchievement(a.id,description:"变化",kind:kind,roof:0,rotation:0,at:a.position))
                XCTAssertEqual(world,before)
                XCTAssertThrowsError(try world.editAchievement(a.id,description:"变化",kind:kind,roof:0))
                XCTAssertEqual(world,before)
            } else if kind != .dock {
                try world.placeAchievement(a.id,description:"已放置",kind:kind,roof:0,rotation:0,at:a.position)
                let placed=world
                XCTAssertThrowsError(try world.placeAchievement(a.id,description:"重复",kind:kind,roof:0,rotation:0,at:a.position))
                XCTAssertEqual(world,placed)
                try world.editAchievement(a.id,description:"编辑",kind:kind,roof:0)
                XCTAssertEqual(world.achievements[0].recordID,a.recordID)
                for theme in [AtlasThemeMode.day,.night] {
                    let e=try XCTUnwrap(AtlasBridgeWorld(world:world,theme:theme).domains.flatMap(\.entities).first{$0.id==a.id.uuidString})
                    XCTAssertEqual(e.festive,!focus)
                    XCTAssertEqual(e.asset,kind.rawValue)
                }
            }
        }}
    }
    func testMigrationOnlyChangesIneligibleFocusArtworkAndIsIdempotent() throws {
        for focus in [false,true] {for placed in [false,true] {for kind in AchievementKind.allCases {
            var world=fixture(focus:focus,kind:kind,placed:placed),expected=world
            if focus && !plants.contains(kind) {expected.achievements[0].kind = .pineTree}
            let shouldChange=world != expected
            XCTAssertEqual(world.migrateFocusPlants(),shouldChange)
            XCTAssertEqual(world,expected)
            XCTAssertFalse(world.migrateFocusPlants())
            XCTAssertEqual(try JSONDecoder().decode(AchievementAtlas.self,from:JSONEncoder().encode(world)),expected)
        }}}
    }
    @MainActor func testMigrationPersistsAndFailedSavesDoNotPublishChanges() throws {
        let disk=PlantMemoryStore();disk.data.achievementAtlas=fixture(focus:true,kind:.festivalTree,placed:true)
        let legacy=disk.data
        disk.fail=true
        XCTAssertThrowsError(try FocusStore(persistence:disk,automaticallyTick:false))
        XCTAssertEqual(disk.data.achievementAtlas,legacy.achievementAtlas)
        disk.fail=false
        let store=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertEqual(store.achievementAtlas.achievements[0].kind,.pineTree)
        XCTAssertEqual(try FocusStore(persistence:disk,automaticallyTick:false).achievementAtlas,store.achievementAtlas)
        let before=store.achievementAtlas,id=before.achievements[0].id
        disk.fail=true
        XCTAssertThrowsError(try store.updateAchievementAtlas{try $0.editAchievement(id,description:"编辑",kind:.oakTree,roof:0)})
        XCTAssertEqual(store.achievementAtlas,before)
        disk.fail=false
        XCTAssertThrowsError(try store.updateAchievementAtlas{$0.achievements[0].kind = .festivalLights})
        XCTAssertEqual(store.achievementAtlas,before)
    }
}
private final class PlantMemoryStore:PersistenceProtocol {
    var data=StoredData(),fail=false
    func load() throws->StoredData {data}
    func save(_ data:StoredData) throws {if fail {throw CocoaError(.fileWriteNoPermission)};self.data=data}
}
