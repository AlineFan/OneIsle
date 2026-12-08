import Foundation

struct AtlasBridgeWorld:Codable,Equatable {
    struct Entity:Codable,Equatable {
        let id:String,type:String,title:String,asset:String
        let point:[Double]
        let progress:Double
        let festive:Bool
        let rotation:Int
        var route:[[Double]]?=nil
        var roof:UInt32?=nil
    }
    struct Domain:Codable,Equatable {
        let id:String,name:String
        let seed:UInt32
        let polygons:[[[Double]]]
        let green:Double
        let growth:[[Double]]
        let entities:[Entity]
    }
    let version:Int

    let origin:[Double]
    var originTitle:String?
    let domains:[Domain]
    let active:String
    let theme:String
    init(world:AchievementAtlas,history:[FocusRecord]=[],theme:AtlasThemeMode) {
        originTitle=L("启程点")
        origin=[world.journeyOrigin.x,world.journeyOrigin.y];version=1;active=world.activeDomainID.uuidString;self.theme=theme == .night ? "night":"day"
        domains=world.domains.map {d in
            let placed=world.achievements.filter{$0.domainID==d.id && $0.isPlaced}
            let focused=history.filter{$0.task.domainID==d.id && $0.outcome != .interrupted}
            var entities=placed.map{a in Entity(id:a.id.uuidString,type:"achievement",title:a.title,asset:a.kind.rawValue,point:[a.position.x,a.position.y],progress:1,festive:!a.isFocusReward,rotation:a.rotation ?? 0,roof:a.roofColor)}
            entities += world.milestones.filter{$0.domainID==d.id}.map{m in Entity(id:m.id.uuidString,type:"milestone",title:m.title,asset:"clock-tower",point:[m.position.x,m.position.y],progress:m.progress,festive:m.progress==1,rotation:0,route:m.route.samples.map{[$0.x,$0.y]})}
            entities += world.checkpoints.filter{$0.domainID==d.id}.map{m in Entity(id:m.id.uuidString,type:"checkpoint",title:m.title,asset:"lighthouse",point:[m.position.x,m.position.y],progress:m.completed ? 1:0,festive:m.completed,rotation:0)}
            entities += world.cityPieces.filter{$0.domainID==d.id}.map{p in
                let asset:String
                switch p.kind {case .house:asset="cottage";case .hall:asset="academyHall";case .tower:asset="watchtower";case .tree:asset="oakTree";case .pineTree:asset="pineTree";case .road:asset="road"}
                return Entity(id:p.id.uuidString,type:"city",title:p.kind.title,asset:asset,point:[p.position.x,p.position.y],progress:1,festive:false,rotation:p.rotation,roof:p.roof)
            }
            let growth=placed.map{[$0.position.x,$0.position.y]}+focused.map{r in let p=r.mapPoint ?? world.milestones.first{$0.id==r.task.milestoneID || $0.id==r.task.goalID}?.position ?? d.center;return [p.x,p.y]}
            return Domain(id:d.id.uuidString,name:d.name,seed:UInt32(truncatingIfNeeded:d.seed),polygons:d.landPolygons.map{$0.map{[$0.x,$0.y]}},green:d.desert == true ? min(1,Double(placed.count+focused.count)*0.06):1,growth:growth,entities:entities)
        }
    }
    func json() throws -> String {let encoder=JSONEncoder();encoder.outputFormatting=[.sortedKeys];return String(decoding:try encoder.encode(self),as:UTF8.self)}
}
struct AtlasBridgeEvent:Decodable {
    let event:String
    var version:Int?
    var id:String?
    var type:String?
    var domainId:String?
    var point:[Double]?
    var zoom:Double?
    var screen:[Double]?
    var message:String?
    var atlasPoint:AtlasPoint? {guard let point,point.count==2,point.allSatisfy(\.isFinite) else{return nil};return AtlasPoint(x:point[0],y:point[1])}
    var entity:AtlasEntity? {
        guard let id,let uuid=UUID(uuidString:id) else{return nil}
        let kind:AtlasEntity.Kind
        switch type {case "achievement":kind = .achievement;case "milestone":kind = .milestone;case "checkpoint":kind = .checkpoint;case "city":kind = .city;default:return nil}
        return AtlasEntity(kind:kind,id:uuid)
    }
}

/// A timer tick, hover or camera move must not serialize an unchanged atlas.
struct AtlasBridgeCache {
    private var world:AchievementAtlas?
    private var history:[FocusRecord]=[]
    private var theme:AtlasThemeMode?
    private var language:InterfaceLanguage?
    mutating func update(world:AchievementAtlas,history:[FocusRecord],theme:AtlasThemeMode) throws->String? {
        let language=AppLanguage.shared.language
        guard self.world != world || self.history != history || self.theme != theme || self.language != language else{return nil}
        let payload=try AtlasBridgeWorld(world:world,history:history,theme:theme).json()
        self.world=world;self.history=history;self.theme=theme;self.language=language
        return payload
    }
}
