import AppKit
import SwiftUI
@main struct AchievementDeletionReview {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("AchievementDeleteReview-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let store=try FocusStore(persistence:PersistenceManager(fileURL:url),automaticallyTick:false)
        let d=store.achievementAtlas.activeDomain
        try store.updateAchievementAtlas{w in
            w.plant(title:"哈哈测试",note:"完成本次成果记录",kind:.academyHall,at:d.center,domain:d)
            _=try w.recordAchievement("待放置的成绩")
        }
        let size=NSSize(width:1000,height:650)
        let host=NSHostingView(rootView:MapView(store:store).frame(width:size.width,height:size.height))
        let window=NSWindow(contentRect:NSRect(origin:.zero,size:size),styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false;window.contentView=host;host.frame=NSRect(origin:.zero,size:size)
        RunLoop.main.run(until:Date().addingTimeInterval(0.5));host.layoutSubtreeIfNeeded()
        func surface(_ view:NSView)->AtlasPointerSurface.Surface? {
            if let found=view as? AtlasPointerSurface.Surface {return found}
            return view.subviews.compactMap{surface($0)}.first
        }
        guard let pointer=surface(host) else{fatalError("Map pointer view missing")}
        let camera=AtlasCamera(center:.mix(store.achievementAtlas.journeyOrigin,d.center,0.5),zoom:0.85)
        pointer.handlers?.onTap(camera.screen(d.center,size:size))
        RunLoop.main.run(until:Date().addingTimeInterval(0.3));host.layoutSubtreeIfNeeded()
        let bitmap=host.bitmapImageRepForCachingDisplay(in:host.bounds)!
        host.cacheDisplay(in:host.bounds,to:bitmap)
        let output=URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:output.deletingLastPathComponent(),withIntermediateDirectories:true)
        try bitmap.representation(using:.png,properties:[:])!.write(to:output)
        window.close()
    }
}
