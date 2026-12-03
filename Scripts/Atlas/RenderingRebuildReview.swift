import AppKit
import SwiftUI
@main struct RenderingRebuildReview {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let output=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        var w=AchievementAtlas.initial();let d=w.activeDomain
        let center=d.center
        for (i,kind) in [AchievementKind.cottage,.barn,.lighthouse,.watchtower,.academyHall,.cottage,.pineTree,.oakTree].enumerated() {
            let p=AtlasPoint(x:center.x+Double(i%3-1)*110,y:center.y+Double(i/3)*100)
            w.plant(title:kind.title,note:"固定视觉验收场景",kind:kind,at:p,domain:d)
        }
        w.checkpoints=[AtlasCheckpoint(id:UUID(),domainID:d.id,title:"阶段完成",position:AtlasPoint(x:center.x-15,y:center.y-80),completed:true)]
        for mode:AtlasThemeMode in [.day,.night] {
            let suffix=mode == .day ? "day":"night"
            try render(AchievementAtlasCanvas(world:w,camera:AtlasCamera(center:center,zoom:1),theme:mode,state:.idle,animationTime:0),to:output.appendingPathComponent("map-\(suffix).png"),size:NSSize(width:1100,height:780))
            try render(AchievementAtlasCanvas(world:w,camera:AtlasCamera(center:center,zoom:2.5),theme:mode,state:.idle,animationTime:0),to:output.appendingPathComponent("detail-\(suffix)-2.5x.png"),size:NSSize(width:1100,height:780))
            try render(ArtSheet(night:mode == .night),to:output.appendingPathComponent("assets-\(suffix).png"),size:NSSize(width:1100,height:750))
        }
        if let i=w.achievements.firstIndex(where:{$0.kind == .lighthouse}),let shore=d.outline.max(by:{$0.x<$1.x}) {
            let p=AtlasPoint(x:shore.x*0.94+center.x*0.06,y:shore.y*0.94+center.y*0.06)
            w.achievements[i].position=p
            for time in [0.0,8.0] {
                try render(AchievementAtlasCanvas(world:w,camera:AtlasCamera(center:AtlasPoint(x:p.x+70,y:p.y-20),zoom:1.8),theme:.night,state:.idle,animationTime:time),to:output.appendingPathComponent("beacon-night-\(Int(time)).png"),size:NSSize(width:900,height:650))
            }
        }
    }
    @MainActor static func render<V:View>(_ view:V,to url:URL,size:NSSize) throws {
        let host=NSHostingView(rootView:view)
        let window=NSWindow(contentRect:NSRect(origin:.zero,size:size),styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false;window.contentView=host;host.frame=NSRect(origin:.zero,size:size)
        RunLoop.main.run(until:Date().addingTimeInterval(0.35));host.layoutSubtreeIfNeeded()
        let bitmap=host.bitmapImageRepForCachingDisplay(in:host.bounds)!
        host.cacheDisplay(in:host.bounds,to:bitmap)
        try bitmap.representation(using:.png,properties:[:])!.write(to:url)
        window.close()
    }
}
struct ArtSheet:View {
    let night:Bool
    var body:some View {
        Canvas {context,size in
            let p=AtlasPalette(night:night)
            context.fill(Path(CGRect(origin:.zero,size:size)),with:.color(p.paper))
            for i in 0..<5 {var c=context;c.translateBy(x:100+Double(i)*210,y:150);c.scaleBy(x:2.5,y:2.5);LittleCityArt.draw("cottage",at:.zero,rotation:i%4,roof:AchievementAtlas.roofs[i],night:night,unit:15,context:&c)}
            var barn=context;barn.translateBy(x:180,y:420);LittleCityArt.draw("barn",at:.zero,rotation:1,night:night,unit:38,context:&barn)
            var light=context;light.translateBy(x:520,y:470);LittleCityArt.draw("lighthouse",at:.zero,night:night,unit:55,context:&light)
            var forest=context;forest.translateBy(x:730,y:410);forest.scaleBy(x:2.5,y:2.5);ReferenceTreeArt.draw(at:.zero,pine:true,night:night,context:&forest);ReferenceTreeArt.draw(at:CGPoint(x:45,y:10),pine:false,night:night,context:&forest)
            var relief=context;relief.translateBy(x:210,y:650);relief.scaleBy(x:2.2,y:2.2);AtlasRelief.ridge(at:.zero,width:160,height:45,seed:41,highland:true,context:&relief,palette:p)
            var celebration=context;celebration.translateBy(x:720,y:650);celebration.scaleBy(x:2,y:2);AtlasFestiveLayer.tree(at:.zero,time:1,context:&celebration,palette:p);var stall=celebration;stall.translateBy(x:45,y:5);AtlasFestiveLayer.stall(context:&stall,palette:p);AtlasFestiveLayer.garland(from:CGPoint(x:-45,y:-35),to:CGPoint(x:80,y:-25),time:1,context:&celebration,palette:p)
        }
    }
}
