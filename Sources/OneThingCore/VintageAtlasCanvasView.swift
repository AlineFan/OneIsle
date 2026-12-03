import SwiftUI

struct VintageAtlasCanvasView: View {
    var theme: AtlasThemeMode = .day
    var route: AtlasRoute?
    var progress: Double = 0
    var state: FocusAppState = .idle
    var milestones: [AtlasMilestone] = []
    var footprints: [AtlasFootprint] = []
    var zoom: Double = 1
    var showsCat = true
    var compact = false
    var goals:[AtlasGoal]=[]
    var selectedGoalID:UUID?
    var showsLabels=false
    let terrain = AtlasTerrain()
    private var palette: AtlasPalette { AtlasPalette(night: theme == .night) }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let scale = compact ? max(size.width/430,size.height/270) : min(size.width/960,size.height/600)
            let focus = route?.point(at: progress) ?? terrain.origin
            let offset = compact ? CGPoint(x:size.width/2-focus.x*scale,y:size.height/2-focus.y*scale) : CGPoint(x:(size.width-960*scale)/2,y:(size.height-600*scale)/2)
            ZStack(alignment:.topLeading) {
                Canvas { context, _ in
                    context.fill(Path(CGRect(origin:.zero,size:size)),with:.color(palette.paper))
                    context.translateBy(x:offset.x,y:offset.y); context.scaleBy(x:scale,y:scale)
                    drawTerrain(context:&context)
                    drawOtherGoals(context:&context)
                    drawRoute(context:&context)
                }
                if showsCat {
                    PixelCatUFOView(state:state)
                        .position(x:focus.x*scale+offset.x,y:focus.y*scale+offset.y-10)
                        .animation(.easeInOut(duration:0.8),value:progress)
                }
            }.clipped()
        }.accessibilityLabel("手绘旅程地图")
    }
    private func drawTerrain(context: inout GraphicsContext) {
        AtlasTerrainDrawing.draw(context: &context, palette: palette)
    }
    private func drawOtherGoals(context:inout GraphicsContext){
        for (index,goal) in goals.enumerated() {
            let selected=goal.id==selectedGoalID
            if !selected {
                context.stroke(RoughInkRenderer.path(goal.route.samples.map(\.cgPoint),seed:SeededRNG.seed(goal.id),roughness:0.15),with:.color(palette.ink.opacity(0.18)),style:StrokeStyle(lineWidth:1.2/zoom,dash:[4.5/zoom,4.5/zoom]))
            }
            if let end=goal.route.samples.last {
                var landmark=context;landmark.translateBy(x:end.x+12,y:end.y-6);landmark.scaleBy(x:0.65,y:0.65)
                RoughInkRenderer.house(at:.zero,color:palette.roofs[index%palette.roofs.count],context:&landmark,palette:palette,seed:SeededRNG.seed(goal.id))
                if !selected {
                    context.fill(Path(ellipseIn:CGRect(x:end.x-4.2/zoom,y:end.y-4.2/zoom,width:8.4/zoom,height:8.4/zoom)),with:.color(goal.progress>=1 ? Theme.color(hex:0xDFA234):Theme.color(hex:0x946254)))
                }
                if showsLabels {
                    let title=Text(goal.title).font(.custom("Songti SC",size:12/zoom)).foregroundColor(selected ? palette.route:palette.text.opacity(0.75))
                    context.draw(title,at:CGPoint(x:end.x,y:end.y-16/zoom))
                }
            }
        }
    }
    private func drawRoute(context: inout GraphicsContext) {
        guard let route,route.samples.count>1 else { return }
        let endIndex=Int(min(1,max(0,progress))*Double(route.samples.count-1))
        let all=route.samples.map(\.cgPoint)
        context.stroke(RoughInkRenderer.path(all,seed:510,roughness:0.15),with:.color(palette.route.opacity(0.45)),style:StrokeStyle(lineWidth:1.9/zoom,dash:[4.5/zoom,4.5/zoom]))
        if endIndex>0 { context.stroke(RoughInkRenderer.path(Array(all[...endIndex]),seed:510,roughness:0.15),with:.color(palette.route),style:StrokeStyle(lineWidth:2.6/zoom,lineCap:.round)) }
        for milestone in milestones where progress>0 {
            let p=route.point(at:milestone.progress), reached=progress>=milestone.progress
            var marker=context;marker.translateBy(x:p.x,y:p.y);marker.scaleBy(x:1/zoom,y:1/zoom)
            let radius=reached ? 3.8:3.0
            marker.fill(Path(ellipseIn:CGRect(x:-radius,y:-radius,width:radius*2,height:radius*2)),with:.color(reached ? palette.route:palette.paper))
            marker.stroke(Path(ellipseIn:CGRect(x:-radius,y:-radius,width:radius*2,height:radius*2)),with:.color(palette.ink),lineWidth:1.1)
            if reached {var flag=Path();flag.move(to:CGPoint(x:0,y:-3.5));flag.addLine(to:CGPoint(x:0,y:-11.5));flag.addLine(to:CGPoint(x:6.5,y:-9));flag.addLine(to:CGPoint(x:0,y:-6.5));marker.fill(flag,with:.color(palette.route))}
            if showsLabels && !compact {marker.draw(Text(milestone.title).font(.system(size:10,weight:.semibold)).foregroundColor(palette.text.opacity(0.72)),at:CGPoint(x:0,y:13))}
        }
        if zoom>=1.8,let goal=goals.first(where:{$0.id==selectedGoalID}) {
            let count=min(goal.completedSteps,28)
            if count>0 {for step in 1...count {
                let p=route.point(at:Double(step)/Double(count+1)*progress),radius=1.8/zoom
                context.fill(Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:radius*2,height:radius*2)),with:.color(palette.route.opacity(0.65)))
            }}
        }
        if let p=route.samples.last {
            context.fill(Path(ellipseIn:CGRect(x:p.x-5.6/zoom,y:p.y-5.6/zoom,width:11.2/zoom,height:11.2/zoom)),with:.color(progress>=1 ? Theme.color(hex:0xDFA234):palette.route))
            context.stroke(Path(ellipseIn:CGRect(x:p.x-9.5/zoom,y:p.y-9.5/zoom,width:19/zoom,height:19/zoom)),with:.color(palette.route.opacity(0.28)),lineWidth:1.4/zoom)
        }
    }
}

struct AtlasMilestone: Identifiable, Codable, Equatable {
    var id=UUID()
    var title:String
    var progress:Double
}
struct AtlasFootprint: Identifiable {
    let id:UUID
    let title:String
    let progress:Double
    let date:Date
    struct Cluster { var progress:Double; var count:Int; var ids:[UUID] }
    static func cluster(_ items:[Self],route:AtlasRoute,zoom:Double)->[Cluster] {
        var result:[Cluster]=[]
        for item in items.sorted(by:{$0.progress<$1.progress}) {
            if let previous=result.last,route.point(at:previous.progress).distance(to:route.point(at:item.progress))*zoom<12 {
                result[result.count-1].count+=1;result[result.count-1].ids.append(item.id)
            } else { result.append(Cluster(progress:item.progress,count:1,ids:[item.id])) }
        }
        return result
    }
}
