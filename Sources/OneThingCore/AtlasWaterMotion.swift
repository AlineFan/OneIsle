import SwiftUI

/// World-anchored short wave marks, inspired by Little City's time-varying water shader.
struct AtlasWaterMotion:View {
    let world:AchievementAtlas
    let camera:AtlasCamera
    let theme:AtlasThemeMode
    var fixedTime:Double?=nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body:some View {
        let land=AtlasWorldWater.path(domains:world.domains)
        TimelineView(.animation(minimumInterval:1.0/12,paused:reduceMotion || fixedTime != nil)){timeline in
            Canvas {context,size in
                let time=reduceMotion ? 0:(fixedTime ?? timeline.date.timeIntervalSinceReferenceDate)
                let visible=camera.visible(size:size,padding:0),palette=AtlasPalette(night:theme == .night)
                context.translateBy(x:size.width/2,y:size.height/2);context.scaleBy(x:camera.zoom,y:camera.zoom);context.translateBy(x:-camera.center.x,y:-camera.center.y)
                context.clip(to:land,options:.inverse)
                for (width,alpha):(Double,Double) in [(3.2,0.45),(1.3,0.78)] {
                    let foam:UInt32=palette.night ? (width>2 ? 0x5E7A86:0x8CA3AC):(width>2 ? 0xE4E6D2:0xF6F3E4)
                    context.stroke(land,with:.color(Theme.color(hex:foam).opacity(alpha*(0.82+0.18*sin(time*0.35)))),style:StrokeStyle(lineWidth:width+0.4*sin(time*0.35),lineCap:.round,lineJoin:.round,dash:[13,7,24,11],dashPhase:time*0.7))
                }
                for y in stride(from:floor(visible.minY/65)*65,to:visible.maxY,by:65) {
                    for x in stride(from:floor(visible.minX/85)*85,to:visible.maxX,by:85) {
                        let phase=x*0.017+y*0.023,life=(sin(time*0.6+phase)+1)/2
                        var wave=Path()
                        for i in 0...12 {let dx=Double(i)*1.5;let p=CGPoint(x:x+dx+sin(time*0.3+phase)*4,y:y+sin(dx*0.15+time*0.8+phase)*1.6);if i==0 {wave.move(to:p)}else{wave.addLine(to:p)}}
                        let color:UInt32=palette.night ? 0x718B93:(Int(abs(x+y))%2==0 ? 0xF6F3E4:0xDDE1C8)
                        context.stroke(wave,with:.color(Theme.color(hex:color).opacity(0.06+life*0.2)),lineWidth:0.9)
                    }
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
