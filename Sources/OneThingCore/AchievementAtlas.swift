import Foundation

enum AchievementKind:String,Codable,CaseIterable {
    case pineTree,oakTree,cottage,watchtower,academyHall,grass,daisy,poppy,lavender,birch,blossom,barn,lighthouse,festivalTree,celebrationFlags,festivalLights,mill,road,fountain,stall,dock,marble
    var title:String {switch self{case .fountain:return L("喷泉");case .stall:return L("摊位");case .dock:return L("码头");case .marble:return L("大理石台");case .mill:return L("风车");case .road:return L("小径");case .pineTree:return L("松树");case .oakTree:return L("橡树");case .cottage:return L("小屋");case .watchtower:return L("石塔");case .academyHall:return L("会馆");case .grass:return L("草皮");case .daisy:return L("雏菊");case .poppy:return L("虞美人");case .lavender:return L("薰衣草");case .birch:return L("柏树");case .blossom:return L("果树");case .barn:return L("谷仓");case .lighthouse:return L("灯塔");case .festivalTree:return L("庆典树");case .celebrationFlags:return L("庆典彩旗");case .festivalLights:return L("节日灯串")}}
    var isDecoration:Bool {[.festivalTree,.celebrationFlags,.festivalLights].contains(self)}
    var isPlant:Bool {isTree || [.grass,.daisy,.poppy,.lavender].contains(self)}
    static let focusChoices:[Self]=[.pineTree,.oakTree,.birch,.blossom,.grass,.daisy,.poppy,.lavender]
    var isTree:Bool {[.pineTree,.oakTree,.birch,.blossom].contains(self)}
}
struct MapDomain:Identifiable,Codable,Equatable {
    let id:UUID
    var name:String
    var accent:UInt32
    var center:AtlasPoint
    var radiusX:Double
    var radiusY:Double
    let seed:UInt64
    var outline:[AtlasPoint]
    var islands:[[AtlasPoint]]?=nil
    var expanded:Bool?=nil
    var desert:Bool?=nil
    var landPolygons:[[AtlasPoint]] {[outline]+(islands ?? [])}
    var originalShore:Int? {expanded == true ? nil:referenceShore}
    var referenceShore:Int? {switch seed {case 107:return 0;case 223:return 2;case 339:return 1;default:return nil}}
    var bounds:CGRect {
        let points=landPolygons.flatMap{$0},xs=points.map(\.x),ys=points.map(\.y)
        return CGRect(x:xs.min()!-12,y:ys.min()!-12,width:xs.max()!-xs.min()!+24,height:ys.max()!-ys.min()!+24)
    }
}
struct DomainLink:Codable,Equatable {
    let from:UUID
    let to:UUID
    let a:AtlasPoint
    let b:AtlasPoint
    var isBridge:Bool {a.distance(to:b)<82}
}
struct MapAchievement:Identifiable,Codable,Equatable {
    let id:UUID
    var domainID:UUID
    var title:String
    var kind:AchievementKind
    var roofColor:UInt32
    var position:AtlasPoint
    let seed:UInt64
    let minutes:Int
    let completedAt:Date
    var note:String
    var obsidianPath:String?
    var recordID:UUID?
    var placed:Bool? = nil
    var rotation:Int? = nil
    var isPlaced:Bool {placed ?? true}
    var isFocusReward:Bool {recordID != nil}
    func allows(_ kind:AchievementKind)->Bool {!isFocusReward || kind.isPlant}
}
struct DomainMilestone:Identifiable,Codable,Equatable {
    let id:UUID
    let domainID:UUID
    var title:String
    var position:AtlasPoint
    var targetSteps:Int
    var completedSteps:Int
    var kind:AchievementKind
    let seed:UInt64
    var route:AtlasRoute
    var progress:Double {min(1,max(0,Double(completedSteps)/Double(max(1,targetSteps))))}
    var stage:Stage {progress<=0 ? .blueprint : (progress<1 ? .building:.done)}
    enum Stage:String {case blueprint,building,done}
}
struct AtlasEntity:Equatable,Hashable {
    enum Kind:Hashable {case achievement,milestone,city,checkpoint}
    var kind:Kind
    var id:UUID
}
struct AchievementAtlas:Codable,Equatable {
    var domains:[MapDomain]
    var links:[DomainLink]
    var milestones:[DomainMilestone]
    var achievements:[MapAchievement]
    var activeDomainID:UUID
    var city:[CityPiece]?=nil
    var journeyVersion:Int?=nil
    var layoutVersion:Int?=nil
    var milestoneMarkers:[AtlasCheckpoint]?=nil
    var festiveOverride:Bool?=nil
    var festiveEnabled:Bool {festiveOverride ?? checkpoints.contains{$0.completed}}
    var journeyAnchor:AtlasPoint?=nil
    private static let legacyOrigin=AtlasPoint(x:(54-480)*1.3,y:(253-300)*1.3)
    var journeyOrigin:AtlasPoint {journeyAnchor ?? Self.legacyOrigin}
    // Locate once beside the actual domain cluster, then persist independently of deletion.
    mutating func anchorJourney() {
        guard journeyAnchor==nil else{return}
        let polygons=domains.flatMap(\.landPolygons),points=polygons.flatMap{$0}
        guard !points.isEmpty else{return}
        func clearance(_ p:AtlasPoint)->Double {
            if polygons.contains(where:{AtlasDomainGeometry.contains(p,in:$0)}) {return 0}
            return polygons.flatMap { poly in poly.indices.map { i -> Double in
                let a=poly[i],b=poly[(i+1)%poly.count],dx=b.x-a.x,dy=b.y-a.y
                let t=max(0,min(1,((p.x-a.x)*dx+(p.y-a.y)*dy)/max(0.0001,dx*dx+dy*dy)))
                return p.distance(to:AtlasPoint(x:a.x+t*dx,y:a.y+t*dy))
            }}.min() ?? 0
        }
        let oldClearance=clearance(Self.legacyOrigin)
        if oldClearance>=50 && oldClearance<180 {journeyAnchor=Self.legacyOrigin;return}
        let left=points.map(\.x).min()!-120,right=points.map(\.x).max()!+120
        let top=points.map(\.y).min()!-120,bottom=points.map(\.y).max()!+120
        let center=AtlasPoint(x:(left+right)/2,y:(top+bottom)/2),step=max(40,max(right-left,bottom-top)/40)
        var best=Self.legacyOrigin,score=Double.infinity
        for y in stride(from:top,through:bottom,by:step) {for x in stride(from:left,through:right,by:step) {
            let p=AtlasPoint(x:x,y:y),gap=clearance(p)
            guard gap>=60 else{continue}
            let value=p.distance(to:center)+gap*2
            if value<score {best=p;score=value}
        }}
        journeyAnchor=best
        for i in milestones.indices {milestones[i].route=journeyRoute(to:milestones[i].position)}
    }
    var activeDomain:MapDomain {domains.first{$0.id==activeDomainID} ?? domains[0]}
    static let pigments:[UInt32]=[0x7FA372,0x6590AF,0xCE9B4B,0xC66D57,0x92749A]
    static let roofs:[UInt32]=[0x47788D,0xC79940,0xC5522F,0x7EAA61,0x8E9599]
    static func initial(goals:[AtlasGoal]=[],history:[FocusRecord]=[])->Self {
        let names=[L("AI 研发领域"),L("产品与设计"),L("阅读与写作")]
        let domains=[0,2,1].enumerated().map { i,shore -> MapDomain in
            let outline=AtlasGeography.shared.shores[shore].map{AtlasPoint(x:($0.x-480)*1.3,y:($0.y-300)*1.3)}
            let xs=outline.map(\.x),ys=outline.map(\.y),left=xs.min()!,right=xs.max()!,top=ys.min()!,bottom=ys.max()!
            let centers=[AtlasPoint(x:-190,y:0),AtlasPoint(x:385,y:-175),AtlasPoint(x:175,y:285)]
            return MapDomain(id:UUID(),name:names[i],accent:pigments[i],center:centers[i],radiusX:(right-left)/2,radiusY:(bottom-top)/2,seed:UInt64(107+i*116),outline:outline)
        }
        let bridges=AtlasGeography.shared.bridges
        let links=[DomainLink(from:domains[0].id,to:domains[2].id,a:AtlasPoint(x:(bridges[0].0.x-480)*1.3,y:(bridges[0].0.y-300)*1.3),b:AtlasPoint(x:(bridges[0].1.x-480)*1.3,y:(bridges[0].1.y-300)*1.3)),DomainLink(from:domains[0].id,to:domains[1].id,a:AtlasPoint(x:(bridges[1].0.x-480)*1.3,y:(bridges[1].0.y-300)*1.3),b:AtlasPoint(x:(bridges[1].1.x-480)*1.3,y:(bridges[1].1.y-300)*1.3))]
        var world=Self(domains:domains,links:links,milestones:[],achievements:[],activeDomainID:domains[0].id,journeyVersion:1,layoutVersion:2,journeyAnchor:Self.legacyOrigin)
        // Import existing user progress; demo achievements are never mixed into the live store.
        for (i,goal) in goals.enumerated() {
            let d=domains[i%domains.count]
            let p=AtlasDomainGeometry.snap(AtlasPoint(x:d.center.x+Double(i%3-1)*60,y:d.center.y-25),inside:d)
            world.addMilestone(title:goal.title,steps:goal.targetSteps,kind:.academyHall,at:p,domain:d,id:goal.id,completed:goal.completedSteps)
        }
        for record in history.reversed() where record.outcome != .interrupted {
            world.activeDomainID=world.milestones.first{$0.id==record.task.goalID}?.domainID ?? domains[0].id
            world.grow(record:record,advance:false,pending:false)
        }
        world.activeDomainID=domains[0].id
        return world
    }
    func domain(at point:AtlasPoint)->MapDomain {
        domains.first{AtlasDomainGeometry.contains(point,in:$0)} ?? domains.min{$0.center.distance(to:point)<$1.center.distance(to:point)}!
    }
    func hit(_ point:AtlasPoint,zoom:Double)->AtlasEntity? {
        // Include the visible crown/roof, not just the ground anchor.
        if let a=achievements.last(where:{$0.isPlaced && $0.kind == .lighthouse && CGRect(x:$0.position.x-14,y:$0.position.y-84,width:50,height:98).contains(point.cgPoint)}) {return AtlasEntity(kind:.achievement,id:a.id)}
        if let m=checkpoints.last(where:{CGRect(x:$0.position.x-26,y:$0.position.y-65,width:52,height:75).contains(point.cgPoint)}) {return AtlasEntity(kind:.checkpoint,id:m.id)}
        let radius=max(12,18/sqrt(zoom))
        let margin=max(2,5/zoom)
        if let m=milestones.reversed().first(where:{
            GoalTowerArt.bounds.offsetBy(dx:$0.position.x,dy:$0.position.y).insetBy(dx:-margin,dy:-margin).contains(point.cgPoint)
        }) {return AtlasEntity(kind:.milestone,id:m.id)}
        if let a=achievements.filter({$0.isPlaced && $0.kind != .grass}).min(by:{min($0.position.distance(to:point),AtlasPoint(x:$0.position.x,y:$0.position.y-13).distance(to:point))<min($1.position.distance(to:point),AtlasPoint(x:$1.position.x,y:$1.position.y-13).distance(to:point))}),
           min(a.position.distance(to:point),AtlasPoint(x:a.position.x,y:a.position.y-13).distance(to:point))<(a.kind == .grass ? 44:radius) {return AtlasEntity(kind:.achievement,id:a.id)}
        if let a=achievements.last(where:{$0.isPlaced && $0.kind == .grass && $0.position.distance(to:point)<44}) {return AtlasEntity(kind:.achievement,id:a.id)}
        if let p=cityPieces.last(where:{min($0.position.distance(to:point),AtlasPoint(x:$0.position.x,y:$0.position.y-12).distance(to:point))<radius}) {return AtlasEntity(kind:.city,id:p.id)}
        return nil
    }
    mutating func expand(name:String,accent:UInt32,id:UUID=UUID())->MapDomain {
        let seed=SeededRNG.seed(id)
        let shape=AtlasDomainGeometry.archipelago(id:id,name:name,accent:accent,center:AtlasPoint(x:0,y:0),seed:seed)
        let rx=shape.radiusX,ry=shape.radiusY
        let scenery=AtlasGeography.shared.shores.dropFirst(3).map { polygon -> (AtlasPoint,Double) in
            let points=polygon.map{AtlasPoint(x:($0.x-480)*1.3,y:($0.y-300)*1.3)}
            let c=AtlasPoint(x:points.map(\.x).reduce(0,+)/Double(points.count),y:points.map(\.y).reduce(0,+)/Double(points.count))
            return (c,points.map{$0.distance(to:c)}.max()!)
        }
        var index=1,center=AtlasPoint(x:0,y:0)
        while true {
            let radius=150+Double(index)*12,angle=Double(index)*2.399963229728653+Double(domains.count)*0.7
            center=AtlasPoint(x:cos(angle)*radius,y:sin(angle)*radius*0.78)
            if center.distance(to:journeyOrigin)>max(rx,ry)*1.12+60,scenery.allSatisfy({center.distance(to:$0.0)>max(rx,ry)*1.12+$0.1+28}),domains.allSatisfy({$0.center.distance(to:center)>max(rx,ry)*1.12+max($0.radiusX,$0.radiusY)*1.12+28}) {break}
            index+=1
        }
        let domain=AtlasDomainGeometry.archipelago(id:id,name:name.isEmpty ? L("新领域 {0}", domains.count+1):name,accent:accent,center:center,seed:seed)
        let nearest=domains.min{$0.center.distance(to:center)<$1.center.distance(to:center)}!
        links.append(AtlasDomainGeometry.link(domain,nearest));domains.append(domain);activeDomainID=id
        return domain
    }
    @discardableResult mutating func addMilestone(title:String,steps:Int,kind:AchievementKind,at point:AtlasPoint,domain:MapDomain,id:UUID=UUID(),completed:Int=0)->UUID {
        let position=AtlasDomainGeometry.snap(point,inside:domain)
        let route=journeyRoute(to:position)
        milestones.append(DomainMilestone(id:id,domainID:domain.id,title:title.isEmpty ? L("阶段目标"):title,position:position,targetSteps:max(1,steps),completedSteps:min(max(0,completed),max(1,steps)),kind:kind,seed:SeededRNG.seed(id),route:route))
        activeDomainID=domain.id;return id
    }
    // Flight routes can cross water; every goal branches from the same departure point.
    func journeyRoute(to destination:AtlasPoint)->AtlasRoute {
        AtlasRoute(samples:(0...256).map{.mix(journeyOrigin,destination,Double($0)/256)})
    }
    mutating func migrateJourney(preserving goalIDs:Set<UUID>) {
        guard journeyVersion==nil else{return}
        milestones=milestones.compactMap { milestone in
            var m=milestone
            if let d=domains.first(where:{$0.id==m.domainID}),d.originalShore==nil,
               m.title.hasSuffix("启程点"),m.kind == .watchtower,m.targetSteps==10 {
                let generated=AtlasDomainGeometry.snap(AtlasPoint(x:d.center.x-d.radiusX*0.28,y:d.center.y+d.radiusY*0.12),inside:d)
                // Recognize the old factory position even when the domain has since been renamed.
                if m.position.distance(to:generated)<0.001 {
                    if m.completedSteps==0 && !goalIDs.contains(m.id) {return nil}
                    m.title="\(d.name)目标"
                }
            }
            m.route=journeyRoute(to:m.position)
            return m
        }
        journeyVersion=1
    }
    @discardableResult mutating func plant(title:String,note:String,kind:AchievementKind,at point:AtlasPoint,domain:MapDomain,now:Date=Date())->UUID {
        let id=UUID()
        achievements.append(MapAchievement(id:id,domainID:domain.id,title:title.isEmpty ? L("专注成果"):title,kind:kind,roofColor:domain.accent,position:AtlasDomainGeometry.snap(point,inside:domain),seed:SeededRNG.seed(id),minutes:0,completedAt:now,note:note,obsidianPath:nil,recordID:nil))
        activeDomainID=domain.id;return id
    }
    mutating func advance(_ id:UUID,by steps:Int) {
        guard let i=milestones.firstIndex(where:{$0.id==id}) else{return}
        milestones[i].completedSteps=min(milestones[i].targetSteps,max(0,milestones[i].completedSteps+steps))
    }
    @discardableResult mutating func grow(record:FocusRecord,advance:Bool=true,pending:Bool=true)->UUID? {
        guard record.outcome != .interrupted,!achievements.contains(where:{$0.recordID==record.id}) else{return nil}
        let boundMilestone=milestones.first{$0.id==(record.task.milestoneID ?? record.task.goalID)}
        let d=domains.first{$0.id==(record.task.domainID ?? boundMilestone?.domainID)} ?? activeDomain
        var rng=SeededRNG(seed:SeededRNG.seed(record.id)),point=d.center
        for _ in 0..<180 {
            let angle=rng.unit()*Double.pi*2,r=0.25+rng.unit()*0.42
            point=AtlasDomainGeometry.snap(AtlasPoint(x:d.center.x+cos(angle)*d.radiusX*r,y:d.center.y+sin(angle)*d.radiusY*r),inside:d)
            if cityPieces.allSatisfy({$0.position.distance(to:point)>20}) && achievements.filter({$0.domainID==d.id}).allSatisfy({$0.position.distance(to:point)>20}) && milestones.filter({$0.domainID==d.id}).allSatisfy({$0.position.distance(to:point)>30}) {break}
        }
        let id=record.id
        achievements.append(MapAchievement(id:id,domainID:d.id,title:record.task.title,kind:record.focusedSeconds>=2700 ? .oakTree:.pineTree,roofColor:d.accent,position:point,seed:SeededRNG.seed(id),minutes:max(0,Int((record.focusedSeconds/60).rounded())),completedAt:record.endedAt,note:record.notes,obsidianPath:nil,recordID:record.id,placed:!pending))
        if advance,let m=boundMilestone ?? milestones.first(where:{$0.domainID==d.id && $0.progress<1}) {self.advance(m.id,by:1)}
        return id
    }
}
