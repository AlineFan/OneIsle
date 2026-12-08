import XCTest
@testable import OneThingCore

final class BridgeCachePropertyTests:XCTestCase {
    func testUnchangedSnapshotsNeverEncodeAgainAndChangesCannotStayStale() throws {
        for count in [0,1,10,100] {
            var world=AchievementAtlas.initial(),cache=AtlasBridgeCache()
            for i in 0..<count {_=try world.recordAchievement("成绩 \(i)")}
            for theme in [AtlasThemeMode.day,.night] {
                let payload=try XCTUnwrap(cache.update(world:world,history:[],theme:theme))
                XCTAssertEqual(payload,try AtlasBridgeWorld(world:world,theme:theme).json())
                for _ in 0..<50 {XCTAssertNil(try cache.update(world:world,history:[],theme:theme))}
                try world.renameDomain(world.activeDomainID,to:"改名 \(count) \(theme)")
                XCTAssertNotNil(try cache.update(world:world,history:[],theme:theme))
                world.activeDomainID=world.domains.last!.id
                var task=FocusTask(title:"专注",plannedSeconds:60);task.domainID=world.activeDomainID
                var history=[FocusRecord(id:UUID(),task:task,startedAt:Date(),endedAt:Date(),focusedSeconds:60,overtimeSeconds:0,tags:[],notes:"")]
                XCTAssertNotNil(try cache.update(world:world,history:history,theme:theme))
                XCTAssertNil(try cache.update(world:world,history:history,theme:theme))
                history[0].notes="修改复盘";XCTAssertNotNil(try cache.update(world:world,history:history,theme:theme))
                XCTAssertNotNil(try cache.update(world:world,history:[],theme:theme))
            }
        }
    }
    func testSnapshotEncodingPerformanceBaseline() throws {
        var world=AchievementAtlas.initial()
        for i in 0..<1000 {_=try world.recordAchievement("第 \(i) 次成绩")}
        let clock=ContinuousClock(),iterations=100
        let uncached=try clock.measure{for _ in 0..<iterations {_=try AtlasBridgeWorld(world:world,theme:.day).json()}}
        var cache=AtlasBridgeCache();_ = try cache.update(world:world,history:[],theme:.day)
        let cached=try clock.measure{for _ in 0..<iterations {XCTAssertNil(try cache.update(world:world,history:[],theme:.day))}}
        print("BRIDGE_BENCHMARK iterations=\(iterations) records=1000 uncached=\(uncached) cached=\(cached)")
    }
}
