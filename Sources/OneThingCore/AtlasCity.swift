import Foundation

enum CityKind:String,Codable,CaseIterable {
    case house,hall,tower,tree,pineTree,road
    var title:String {switch self {case .house:return L("住宅");case .hall:return L("会馆");case .tower:return L("石塔");case .tree:return L("橡树");case .pineTree:return L("松树");case .road:return L("道路")}}
}
struct CityPiece:Identifiable,Codable,Equatable {
    var id=UUID()
    var kind:CityKind
    var column:Int
    var row:Int
    var rotation:Int
    var floors=1
    var roof:UInt32=0x6D8CCF
    var domainID:UUID
    var width:Int {kind == .hall && rotation%2==0 ? 2:1}
    var depth:Int {kind == .hall && rotation%2 != 0 ? 2:1}
    var cells:[String] {(column..<column+width).flatMap{x in (row..<row+depth).map{"\(x):\($0)"}}}
    var position:AtlasPoint {AtlasCity.point(Double(column)+Double(width)/2,Double(row)+Double(depth)/2)}
    var outline:[AtlasPoint] {[(0.08,0.08),(Double(width)-0.08,0.08),(Double(width)-0.08,Double(depth)-0.08),(0.08,Double(depth)-0.08)].map{AtlasCity.point(Double(column)+$0.0,Double(row)+$0.1)}}
    var meshName:String {kind == .hall ? "hall":(kind == .tower ? "tower":(floors==1 ? "longhouse":(floors==2 ? "townhouse":"tallhouse")))}
}
enum CityPlacementError:LocalizedError {
    case water,occupied,height,noRoom
    var errorDescription:String? {switch self {case .water:return L("请放在陆地上，避开河岸");case .occupied:return L("这个位置已经有建筑或目标");case .height:return L("住宅最多叠加三层");case .noRoom:return L("这个领域没有足够空地生成小镇")}}
}
enum AtlasCity {
    static let stepX=22/sqrt(2.0),stepY=22/sqrt(2.0)*0.58
    static func point(_ x:Double,_ z:Double)->AtlasPoint {AtlasPoint(x:(x-z)*stepX,y:(x+z)*stepY)}
    static func cell(_ point:AtlasPoint)->(Int,Int) {(Int(floor((point.x/stepX+point.y/stepY)/2)),Int(floor((point.y/stepY-point.x/stepX)/2)))}
}
extension AchievementAtlas {
    var cityPieces:[CityPiece] {get{city ?? []}set{city=newValue}}
    mutating func seedReferenceVillages() {
        // Village landmarks transcribed in the map's 960 × 600 drawing coordinates.
        // These are editable scenery, never fabricated focus achievements.
        let sites:[(Double,Double)] = [
            (244,265),(273,257),(303,268),(247,286),(285,285),(306,295),(164,290),
            (323,236),(422,168),(535,122),(543,271),(578,309),(626,288),(600,299),(652,300),(594,328),(615,333),(650,330),
            (691,171),(710,181),(734,163),(729,198),(762,192),(802,151),(809,135),(830,150),(843,130),(830,115),(908,168),
            (291,400),(278,408),(356,431),(481,365),(129,468),(158,485),(190,488),(120,507),(88,330),
            (492,494),(581,479),(598,460),(608,485),(585,514),(621,510),(641,499),
            (790,444),(809,433),(851,407),(870,405),(873,428),(894,440)
        ]
        cityPieces=[]
        for (i,site) in sites.enumerated() {
            let point=AtlasPoint(x:(site.0-480)*1.3,y:(site.1-300)*1.3)
            let p=cityDraft(kind:.house,at:point,rotation:i%4,roof:Self.roofs[i%4])
            if cityIssue(p)==nil {try? placeCity(p)}
        }
    }
    func cityDraft(kind:CityKind,at point:AtlasPoint,rotation:Int,roof:UInt32)->CityPiece {
        let cell=AtlasCity.cell(point)
        return CityPiece(kind:kind,column:cell.0,row:cell.1,rotation:rotation%4,roof:roof,domainID:domain(at:point).id)
    }
    func cityIssue(_ piece:CityPiece)->CityPlacementError? {
        guard let domain=domains.first(where:{$0.id==piece.domainID}),piece.outline.allSatisfy({AtlasDomainGeometry.contains($0,in:domain)}) else{return .water}
        let occupied=cityPieces.first{!Set($0.cells).isDisjoint(with:piece.cells)}
        if let occupied {
            if occupied.kind == .house && piece.kind == .house && occupied.column==piece.column && occupied.row==piece.row {return occupied.floors<3 ? nil:.height}
            return .occupied
        }
        if achievements.contains(where:{$0.position.distance(to:piece.position)<20}) || milestones.contains(where:{$0.position.distance(to:piece.position)<24}) {return .occupied}
        return nil
    }
    mutating func placeCity(_ piece:CityPiece) throws {
        if let issue=cityIssue(piece) {throw issue}
        var pieces=cityPieces
        if let i=pieces.firstIndex(where:{$0.column==piece.column && $0.row==piece.row && $0.kind == .house && piece.kind == .house}) {pieces[i].floors+=1}
        else {pieces.append(piece)}
        cityPieces=pieces
    }
    mutating func eraseCity(at point:AtlasPoint) {
        let cell=AtlasCity.cell(point),key="\(cell.0):\(cell.1)"
        cityPieces.removeAll{$0.cells.contains(key)}
    }
    mutating func growTown(in domain:MapDomain) throws -> Int {
        var next=self,rng=SeededRNG(seed:domain.seed+UInt64(cityPieces.count)),added=0
        let origin=AtlasCity.cell(domain.center)
        for radius in 0...9 {
            for dx in -radius...radius {for dz in -radius...radius where max(abs(dx),abs(dz))==radius {
                let x=origin.0+dx,z=origin.1+dz
                let road=dx%4==0 || dz%4==0
                let kind:CityKind=road ? .road:(rng.unit()<0.18 ? .tree:.house)
                var p=CityPiece(kind:kind,column:x,row:z,rotation:Int(rng.unit()*4),roof:Self.roofs[Int(rng.unit()*Double(Self.roofs.count))],domainID:domain.id)
                p.floors=kind == .house ? 1+Int(rng.unit()*2):1
                if next.cityPieces.contains(where:{$0.column==x && $0.row==z}) {continue}
                if next.cityIssue(p)==nil {try next.placeCity(p);added+=1}
                if added==24 {self=next;return added}
            }}
        }
        guard added>=3 else{throw CityPlacementError.noRoom}
        self=next;return added
    }
}
