import XCTest
@testable import OneThingCore

final class WindingRouteGeneratorTests:XCTestCase {
    func testRouteIsDeterministicWindingAndCrossesOnlyBridges() throws {
        let terrain=AtlasTerrain(), generator=WindingRouteGenerator()
        let end=AtlasPoint(x:845,y:490)
        let route=try generator.generate(from:terrain.origin,to:end,seed:42)
        XCTAssertEqual(route,try generator.generate(from:terrain.origin,to:end,seed:42))
        XCTAssertEqual(route.samples.first,terrain.origin)
        XCTAssertEqual(route.samples.last!.x,end.x,accuracy:0.00001)
        XCTAssertEqual(route.samples.last!.y,end.y,accuracy:0.00001)
        XCTAssertTrue(route.samples.allSatisfy{terrain.canWalk($0)})
        let wet=route.samples.filter{terrain.isWater($0)}
        XCTAssertFalse(wet.isEmpty)
        XCTAssertTrue(wet.allSatisfy{terrain.isBridge($0)})
        let a=terrain.origin,b=end,denominator=a.distance(to:b)
        let deviation=route.samples.map{abs((b.y-a.y)*$0.x-(b.x-a.x)*$0.y+b.x*a.y-b.y*a.x)/denominator}.max()!
        XCTAssertGreaterThan(deviation,10)
        XCTAssertNotEqual(route,try generator.generate(from:terrain.origin,to:end,seed:999))
    }
    func testWaterSnapsToLandAndArcLengthSamplingHandlesTenThousandSteps() throws {
        let terrain=AtlasTerrain(),generator=WindingRouteGenerator()
        let water=AtlasPoint(x:350,y:150)
        XCTAssertTrue(terrain.isWater(water));XCTAssertFalse(terrain.canWalk(water))
        let snapped=try generator.nearestLand(to:water)
        XCTAssertTrue(terrain.canWalk(snapped))
        let route=try generator.generate(from:terrain.origin,to:water,seed:5)
        XCTAssertLessThan(route.point(at:1).distance(to:snapped),0.001)
        XCTAssertEqual(route.point(at:-1),route.samples.first)
        XCTAssertEqual(route.point(at:2),route.samples.last)
        let points=(0...10000).map{route.point(at:Double($0)/10000)}
        let distances=zip(points,points.dropFirst()).map{$0.distance(to:$1)}
        XCTAssertGreaterThan(distances.min()!,0)
        XCTAssertLessThan(distances.max()!,route.length/10000*1.02)
        XCTAssertTrue(route.angle(at:0.5).isFinite)
        XCTAssertEqual(try generator.generate(from:terrain.origin,to:terrain.origin,seed:0).samples,[terrain.origin])
        XCTAssertThrowsError(try generator.generate(from:terrain.origin,to:AtlasPoint(x:-4,y:20),seed:0))
    }
}
