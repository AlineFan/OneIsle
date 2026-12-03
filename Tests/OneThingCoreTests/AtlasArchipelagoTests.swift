import XCTest
@testable import OneThingCore

final class AtlasArchipelagoTests:XCTestCase {
    func testGeneratedLandHasRoomForThirtyGoalsAndSeparateUsableIslands() throws {
        for seed in 1...12 {
            var w=AchievementAtlas.initial()
            let d=AtlasDomainGeometry.archipelago(id:UUID(),name:"群岛",accent:0x7FA372,center:AtlasPoint(x:2200,y:2200),seed:UInt64(seed))
            w.domains.append(d);w.activeDomainID=d.id
            XCTAssertTrue((2...4).contains(d.islands!.count))
            XCTAssertGreaterThan(area(d.outline),140000)
            for island in d.islands! {
                XCTAssertFalse(island.contains{AtlasDomainGeometry.contains($0,in:d.outline)})
                let p=center(island)
                XCTAssertTrue(AtlasDomainGeometry.contains(p,in:d))
                XCTAssertEqual(w.domain(at:p).id,d.id)
                XCTAssertEqual(AtlasDomainGeometry.snap(p,inside:d),p)
                XCTAssertNil(w.achievementPlacementIssue(at:p,kind:.pineTree))
                let id=w.addMilestone(title:"岛屿目标",steps:10,kind:.pineTree,at:p,domain:d)
                XCTAssertEqual(w.milestones.first{$0.id==id}?.position,p)
                XCTAssertEqual(w.milestones.last?.route.samples.first,w.journeyOrigin)
            }
            var count=0
            for y in stride(from:d.bounds.minY,to:d.bounds.maxY,by:62) {
                for x in stride(from:d.bounds.minX,to:d.bounds.maxX,by:62) {
                    let p=AtlasPoint(x:x,y:y)
                    if AtlasDomainGeometry.contains(p,in:d.outline),w.achievementPlacementIssue(at:p,kind:.pineTree)==nil {
                        w.addMilestone(title:"目标 \(count)",steps:15,kind:.pineTree,at:p,domain:d);count+=1
                    }
                }
            }
            XCTAssertGreaterThanOrEqual(count,30,"seed \(seed)")
        }
    }
    func testSeededShapePersistenceAndIslandAchievements() throws {
        let id=UUID(),origin=AtlasPoint(x:2100,y:-2300)
        let d=AtlasDomainGeometry.archipelago(id:id,name:"学习",accent:0x7FA372,center:origin,seed:872)
        XCTAssertEqual(d,AtlasDomainGeometry.archipelago(id:id,name:"学习",accent:0x7FA372,center:origin,seed:872))
        XCTAssertNotEqual(d.outline,AtlasDomainGeometry.archipelago(id:id,name:"学习",accent:0x7FA372,center:origin,seed:873).outline)
        var w=AchievementAtlas.initial();w.domains.append(d);w.activeDomainID=id
        let point=center(d.islands![0]),record=try w.recordAchievement("小岛上的成绩")
        try w.placeAchievement(record,description:"完成学习",kind:.oakTree,roof:0,rotation:0,at:point)
        XCTAssertEqual(w.achievements[0].domainID,id);XCTAssertEqual(w.achievements[0].position,point)
        let disk=try PersistenceManager(fileURL:FileManager.default.temporaryDirectory.appendingPathComponent("islands-\(UUID()).json"))
        defer{try? FileManager.default.removeItem(at:disk.fileURL)}
        try disk.save(StoredData(achievementAtlas:w))
        XCTAssertEqual(try disk.load().achievementAtlas,w)
        try w.deleteDomain(id);XCTAssertFalse(w.domains.contains{$0.id==id});XCTAssertTrue(w.achievements.isEmpty)
    }
    func testOldSinglePolygonDomainsDecodeWithoutChangingCoast() throws {
        let d=AtlasDomainGeometry.make(name:"旧领域",accent:0,center:AtlasPoint(x:0,y:0),rx:180,ry:140,seed:22)
        var json=try JSONSerialization.jsonObject(with:JSONEncoder().encode(d)) as! [String:Any]
        json.removeValue(forKey:"islands")
        let decoded=try JSONDecoder().decode(MapDomain.self,from:JSONSerialization.data(withJSONObject:json))
        XCTAssertEqual(decoded,d);XCTAssertEqual(decoded.landPolygons,[d.outline])
    }
    private func area(_ points:[AtlasPoint])->Double {
        abs(points.indices.reduce(0.0){sum,i in let a=points[i],b=points[(i+1)%points.count];return sum+a.x*b.y-b.x*a.y})/2
    }
    private func center(_ points:[AtlasPoint])->AtlasPoint {
        AtlasPoint(x:points.map(\.x).reduce(0,+)/Double(points.count),y:points.map(\.y).reduce(0,+)/Double(points.count))
    }
}
