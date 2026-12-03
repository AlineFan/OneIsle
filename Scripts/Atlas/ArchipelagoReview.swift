import AppKit
import SwiftUI
@main struct ArchipelagoRender {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let folder=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        for seed in [1,5,9] {
            var world=AchievementAtlas.initial()
            let d=AtlasDomainGeometry.archipelago(id:UUID(),name:"学习与创作",accent:0x7FA372,center:AtlasPoint(x:2200,y:2200),seed:UInt64(seed))
            world.domains.append(d);world.activeDomainID=d.id
            if seed==1 {
                var count=0
                for y in stride(from:d.bounds.minY,to:d.bounds.maxY,by:85) {for x in stride(from:d.bounds.minX,to:d.bounds.maxX,by:85) {
                    let p=AtlasPoint(x:x,y:y)
                    if count<30,world.achievementPlacementIssue(at:p,kind:.pineTree)==nil {
                        count+=1;world.addMilestone(title:"目标 \(count)",steps:10,kind:.pineTree,at:p,domain:d)
                    }
                }}
            }
            let camera=AtlasCamera.fit([d],size:NSSize(width:1100,height:850))
            try render(AchievementAtlasCanvas(world:world,camera:camera,theme:.day,state:.idle),to:folder.appendingPathComponent("archipelago-\(seed).png"),size:NSSize(width:1100,height:850))
        }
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
