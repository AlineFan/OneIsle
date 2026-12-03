import SwiftUI

struct AchievementAtlasCanvas:View {
    let world:AchievementAtlas
    let camera:AtlasCamera
    let theme:AtlasThemeMode
    let state:FocusAppState
    var selected:AtlasEntity?
    var hovered:AtlasEntity?
    var achievementPreview:MapAchievement?
    var achievementPreviewValid=true
    var cityPreview:CityPiece?
    var cityPreviewValid=true
    var animationTime:Double?=nil
    var body:some View {
        GeometryReader { geometry in
            let palette=AtlasPalette(night:theme == .night),visible=camera.visible(size:geometry.size)
            ZStack(alignment:.topLeading){
                Canvas {context,size in
                    context.fill(Path(CGRect(origin:.zero,size:size)),with:.color(palette.water))
                    context.translateBy(x:size.width/2,y:size.height/2);context.scaleBy(x:camera.zoom,y:camera.zoom);context.translateBy(x:-camera.center.x,y:-camera.center.y)
                    let landPath=AtlasWorldWater.path(domains:world.domains)
                    AtlasWorldWater.draw(context:&context,land:landPath,bounds:visible,palette:palette)
                    do {
                        var waves=context;waves.clip(to:landPath,options:.inverse)
                        for (ring,wave) in AtlasWorldWater.domainWavePaths(domains:world.domains).enumerated() {
                            waves.stroke(wave,with:.color(palette.waterLine.opacity(AtlasWorldWater.waveAlpha(ring))),lineWidth:0.55)
                        }
                        var scenery=waves;scenery.scaleBy(x:1.3,y:1.3);scenery.translateBy(x:-480,y:-300)
                        for (ring,wave) in AtlasWorldWater.sceneryWavePaths.enumerated() {
                            scenery.stroke(wave,with:.color(palette.waterLine.opacity(AtlasWorldWater.waveAlpha(ring))),lineWidth:0.45)
                        }
                    }
                    var original=context;original.scaleBy(x:1.3,y:1.3);original.translateBy(x:-480,y:-300)
                    AtlasTerrainDrawing.draw(context:&original,palette:palette,drawWater:false,drawBuildings:false,visibleShores:Set(AtlasGeography.shared.shores.indices.filter{$0>2}),drawBridges:false)
                    for link in world.links {
                        guard CGRect(x:min(link.a.x,link.b.x)-1,y:min(link.a.y,link.b.y)-1,width:abs(link.a.x-link.b.x)+2,height:abs(link.a.y-link.b.y)+2).intersects(visible) else{continue}
                        let line=RoughInkRenderer.path([link.a.cgPoint,link.b.cgPoint],seed:50)
                        context.stroke(line,with:.color(link.isBridge ? palette.road:palette.ink.opacity(0.4)),style:StrokeStyle(lineWidth:link.isBridge ? 9:1.2,dash:link.isBridge ? []:[5,5]))
                        if link.isBridge {context.stroke(line,with:.color(palette.ink.opacity(0.7)),style:StrokeStyle(lineWidth:8,dash:[0.6,3]))}
                    }
                    for domain in world.domains where domain.bounds.intersects(visible) {drawLand(domain,context:&context,palette:palette)}
                    do {
                        for m in world.milestones where m.route.samples.count>1 {
                            let points=m.route.samples.map(\.cgPoint)
                            context.stroke(RoughInkRenderer.path(points,seed:m.seed,roughness:0.2),with:.color(palette.route.opacity(0.36)),style:StrokeStyle(lineWidth:1.6,dash:[4.5,4.5]))
                            if m.progress>0 {
                                let count=max(1,Int(Double(points.count-1)*m.progress))
                                context.stroke(RoughInkRenderer.path(Array(points[...count]),seed:m.seed,roughness:0.2),with:.color(palette.route),lineWidth:2.3)
                            }
                        }
                    }
                    let origin=world.journeyOrigin
                    var start=context;start.translateBy(x:origin.x,y:origin.y)
                    start.fill(Path(ellipseIn:CGRect(x:-12,y:-5,width:24,height:10)),with:.color(palette.paper))
                    start.stroke(Path(ellipseIn:CGRect(x:-12,y:-5,width:24,height:10)),with:.color(palette.ink),lineWidth:1)
                    var pole=Path();pole.move(to:CGPoint(x:0,y:0));pole.addLine(to:CGPoint(x:0,y:-33))
                    start.stroke(pole,with:.color(palette.ink),lineWidth:1.8)
                    var flag=Path();flag.move(to:CGPoint(x:0,y:-33));flag.addLine(to:CGPoint(x:22,y:-25));flag.addLine(to:CGPoint(x:0,y:-17));flag.closeSubpath()
                    start.fill(flag,with:.color(palette.route));start.stroke(flag,with:.color(palette.ink),lineWidth:0.7)
                    label("启程点",at:AtlasPoint(x:origin.x,y:origin.y+18),context:&context,palette:palette,size:13)
                    for p in world.cityPieces.filter({$0.kind == .road}) {drawCity(p,context:&context,palette:palette)}
                    for p in world.cityPieces.filter({$0.kind != .road}).sorted(by:{$0.position.y<$1.position.y}) where visible.contains(p.position.cgPoint) {drawCity(p,context:&context,palette:palette)}
                    for a in world.achievements.sorted(by:{$0.kind == .grass && $1.kind != .grass || ($0.kind != .grass && $1.kind != .grass && $0.position.y<$1.position.y)}) where a.isPlaced && visible.contains(a.position.cgPoint) {
                        let highlighted=selected==AtlasEntity(kind:.achievement,id:a.id) || hovered==AtlasEntity(kind:.achievement,id:a.id)
                        var objectContext=context
                        if a.kind == .grass {objectContext.clip(to:Path(AtlasDomainGeometry.landPath(world.domains.flatMap(\.landPolygons))))}
                        drawEntity(at:a.position,kind:a.kind,roof:a.roofColor,seed:a.seed,rotation:a.rotation,highlighted:highlighted,context:&objectContext,palette:palette)
                        if camera.zoom>=1.65 || highlighted {label(a.title,at:AtlasPoint(x:a.position.x,y:a.position.y+17),context:&context,palette:palette,size:9.5)}
                    }
                    for m in world.milestones where visible.contains(m.position.cgPoint) {
                        GoalTowerArt.draw(at:m.position.cgPoint,progress:m.progress,context:&context,palette:palette)
                        label("\(m.title) \(m.completedSteps)/\(m.targetSteps)",at:AtlasPoint(x:m.position.x,y:m.position.y+20),context:&context,palette:palette,size:camera.zoom<0.72 ? 11.5/sqrt(camera.zoom):min(10.5,13/camera.zoom))
                    }
                    for m in world.checkpoints where visible.contains(m.position.cgPoint) {
                        LittleCityArt.draw("mill",at:m.position.cgPoint,night:palette.night,unit:24,context:&context)
                        label(m.title+(m.completed ? " ✓":""),at:AtlasPoint(x:m.position.x,y:m.position.y+17),context:&context,palette:palette,size:10)
                    }
                    if let a=achievementPreview {
                        var ghost=context;ghost.opacity=0.65
                        drawEntity(at:a.position,kind:a.kind,roof:a.roofColor,seed:a.seed,rotation:a.rotation,highlighted:false,context:&ghost,palette:palette)
                        context.stroke(Path(ellipseIn:CGRect(x:a.position.x-22,y:a.position.y-9,width:44,height:18)),with:.color(achievementPreviewValid ? Color.green:Color.red),lineWidth:1.4/camera.zoom)
                    }
                    if let preview=cityPreview {
                        var ghost=context;ghost.opacity=0.55
                        drawCity(preview,context:&ghost,palette:palette)
                        let outline=RoughInkRenderer.path(preview.outline.map(\.cgPoint),seed:1,closed:true,roughness:0)
                        context.fill(outline,with:.color((cityPreviewValid ? Color.green:Color.red).opacity(0.15)))
                        context.stroke(outline,with:.color(cityPreviewValid ? Color.green:Color.red),lineWidth:1.2/camera.zoom)
                    }
                }
                Canvas {c,size in
                    c.translateBy(x:size.width/2,y:size.height/2);c.scaleBy(x:camera.zoom,y:camera.zoom);c.translateBy(x:-camera.center.x,y:-camera.center.y)
                    AtlasTerrainDrawing.drawPaper(context:&c,bounds:visible)
                }.allowsHitTesting(false)
                AtlasWaterMotion(world:world,camera:camera,theme:theme,fixedTime:animationTime)
                AtlasFestiveLayer(world:world,camera:camera,theme:theme,fixedTime:animationTime)
                AtlasAmbientView(world:world,camera:camera,theme:theme,fixedTime:animationTime)
                if camera.zoom>=0.55 {
                    PixelCatUFOView(state:state).scaleEffect(0.8).position(camera.screen(catPosition,size:geometry.size)).allowsHitTesting(false)
                }
                Canvas {context,size in
                    context.fill(Path(CGRect(origin:.zero,size:size)),with:.radialGradient(Gradient(stops:[.init(color:.clear,location:0.65),.init(color:Theme.color(hex:0x7C5A3B).opacity(0.025),location:1)]),center:CGPoint(x:size.width/2,y:size.height/2),startRadius:0,endRadius:hypot(size.width,size.height)/2))
                }.allowsHitTesting(false).accessibilityHidden(true)
            }
        }.accessibilityLabel("成就舆图")
    }
    private var catPosition:AtlasPoint {
        let milestones=world.milestones.filter{$0.domainID==world.activeDomainID}
        let anchor=milestones.last(where:{$0.progress>0 && $0.progress<1}).map{$0.route.point(at:$0.progress)} ?? milestones.last(where:{$0.progress==1})?.position ?? world.journeyOrigin
        return AtlasPoint(x:anchor.x+38,y:anchor.y-38)
    }
    private func drawCity(_ piece:CityPiece,context:inout GraphicsContext,palette:AtlasPalette){
        switch piece.kind {
        case .road:
            context.fill(RoughInkRenderer.path(piece.outline.map(\.cgPoint),seed:1,closed:true,roughness:0.05),with:.color(palette.road))
        case .tree,.pineTree:RoughInkRenderer.tree(at:piece.position.cgPoint,pine:piece.kind == .pineTree,context:&context,palette:palette,seed:71)
        default:LittleCityArt.draw(piece.meshName,at:piece.position.cgPoint,rotation:piece.rotation,roof:piece.roof,night:palette.night,unit:15,context:&context)
        }
    }
    private func label(_ text:String,at point:AtlasPoint,context:inout GraphicsContext,palette:AtlasPalette,size:Double){
        let caption=text.count>26 ? String(text.prefix(25))+"…":text
        let text=Text(caption).font(.custom("Songti SC",size:size)).foregroundColor(palette.text)
        var ink=context;ink.addFilter(.shadow(color:palette.paper.opacity(0.95),radius:1))
        ink.draw(text,at:point.cgPoint)
    }
    private func drawLand(_ domain:MapDomain,context:inout GraphicsContext,palette:AtlasPalette,showLabel:Bool=true){
        AtlasRelief.landscape(polygons:domain.landPolygons.map{$0.map(\.cgPoint)},seed:domain.seed,desert:domain.desert == true,context:&context,palette:palette)
        if showLabel && camera.zoom<1.65 {label(domain.name,at:AtlasPoint(x:domain.center.x,y:domain.center.y-domain.radiusY*0.65),context:&context,palette:palette,size:19)}
    }
    private func drawEntity(at point:AtlasPoint,kind:AchievementKind,roof:UInt32,seed:UInt64,rotation:Int?=nil,highlighted:Bool,context:inout GraphicsContext,palette:AtlasPalette){
        var c=context;c.translateBy(x:point.x,y:point.y)
        if highlighted && !kind.isPlant {c.stroke(Path(ellipseIn:CGRect(x:-24,y:-22,width:48,height:44)),with:.color(palette.route.opacity(0.5)),lineWidth:1.5)}
        switch kind {
        case .grass,.daisy,.poppy,.lavender,.birch,.blossom:AtlasPlantArt.draw(kind,at:.zero,seed:seed,context:&c,palette:palette)
        case .pineTree,.oakTree:RoughInkRenderer.tree(at:.zero,pine:kind == .pineTree,context:&c,palette:palette,seed:seed)
        case .cottage:LittleCityArt.draw("cottage",at:.zero,rotation:rotation ?? Int(seed%4),roof:roof,night:palette.night,unit:15,context:&c)
        case .watchtower:LittleCityArt.draw("tower",at:.zero,roof:roof,night:palette.night,unit:18,context:&c)
        case .academyHall:LittleCityArt.draw("hall",at:.zero,rotation:rotation ?? Int(seed%4),roof:roof,night:palette.night,unit:18,context:&c)
        case .barn:LittleCityArt.draw("barn",at:.zero,rotation:rotation ?? Int(seed%4),night:palette.night,unit:17,context:&c)
        case .lighthouse:LittleCityArt.draw("lighthouse",at:.zero,night:palette.night,unit:22,context:&c)
        }
    }
}
