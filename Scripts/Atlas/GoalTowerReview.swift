import AppKit
import SwiftUI
@main struct GoalTowerRender {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let folder=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        for night in [false,true] {
            try render(TowerComparison(night:night),to:folder.appendingPathComponent(night ? "towers-night.png":"towers-day.png"),size:NSSize(width:1080,height:470))
        }
        var world=AchievementAtlas.initial();let d=world.activeDomain
        world.addMilestone(title:"输出5个AI学习的视频",steps:15,kind:.pineTree,at:d.center,domain:d,completed:3)
        world.plant(title:"完成第一篇笔记",note:"",kind:.oakTree,at:AtlasPoint(x:d.center.x+100,y:d.center.y+15),domain:d)
        try render(AchievementAtlasCanvas(world:world,camera:AtlasCamera(center:AtlasPoint(x:d.center.x+30,y:d.center.y-45),zoom:2.2),theme:.day,state:.idle,selected:AtlasEntity(kind:.achievement,id:world.achievements[0].id),hovered:AtlasEntity(kind:.milestone,id:world.milestones[0].id)),to:folder.appendingPathComponent("map-goal.png"),size:NSSize(width:1000,height:650))
    }
    @MainActor static func render<V:View>(_ view:V,to url:URL,size:NSSize) throws {
        let hosting=NSHostingView(rootView:view)
        let window=NSWindow(contentRect:NSRect(origin:.zero,size:size),styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false;window.contentView=hosting;hosting.frame=NSRect(origin:.zero,size:size)
        RunLoop.main.run(until:Date().addingTimeInterval(0.4));hosting.layoutSubtreeIfNeeded()
        let bitmap=hosting.bitmapImageRepForCachingDisplay(in:hosting.bounds)!
        hosting.cacheDisplay(in:hosting.bounds,to:bitmap)
        try bitmap.representation(using:.png,properties:[:])!.write(to:url)
        window.close()
    }
}

struct TowerComparison:View {
    let night:Bool
    var body:some View {
        let palette=AtlasPalette(night:night)
        ZStack {
            palette.paper
            Canvas { context,_ in
                for i in 0..<6 {
                    var c=context;c.translateBy(x:90+Double(i)*180,y:320);c.scaleBy(x:2.1,y:2.1)
                    if i==0 {RoughInkRenderer.tree(at:.zero,pine:true,context:&c,palette:palette,seed:17)}
                    else if i==1 {LittleCityArt.draw("longhouse",at:.zero,roof:0xC4523A,night:night,unit:13,context:&c)}
                    else if i==2 {LittleCityArt.draw("tower",at:.zero,night:night,unit:18,context:&c)}
                    else {GoalTowerArt.draw(at:.zero,progress:[0.0,0.4,1.0][i-3],context:&c,palette:palette)}
                    let names=["成就 · 松树","成就 · 小屋","成就 · 石塔","目标 · 未开始","目标 · 进行中","目标 · 已完成"]
                    context.draw(Text(names[i]).font(.system(size:15)).foregroundColor(palette.text),at:CGPoint(x:90+Double(i)*180,y:380))
                }
            }
        }
    }
}
