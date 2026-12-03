import SwiftUI

/// A separate light layer keeps smoke animation from redrawing the terrain.
struct AtlasAmbientView:View {
    let world:AchievementAtlas
    let camera:AtlasCamera
    let theme:AtlasThemeMode
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var fixedTime:Double?=nil
    var body:some View {
        TimelineView(.animation(minimumInterval:1.0/20,paused:reduceMotion || fixedTime != nil)){timeline in
            Canvas {context,size in
                let visible=camera.visible(size:size),palette=AtlasPalette(night:theme == .night)
                let time=reduceMotion ? 0:(fixedTime ?? timeline.date.timeIntervalSinceReferenceDate)
                context.translateBy(x:size.width/2,y:size.height/2);context.scaleBy(x:camera.zoom,y:camera.zoom);context.translateBy(x:-camera.center.x,y:-camera.center.y)
                for a in world.achievements where a.isPlaced && !a.kind.isPlant && a.kind != .lighthouse && a.kind != .barn && visible.contains(a.position.cgPoint) {
                    let height=a.kind == .watchtower ? 46.0:(a.kind == .academyHall ? 42:25)
                    for i in 0..<4 {
                        let phase=(time/4.8+Double(i)/4+Double(a.seed%97)/97).truncatingRemainder(dividingBy:1)
                        let x=a.position.x+sin(phase*3.6+Double(a.seed%7))*5+phase*8
                        let y=a.position.y-height-phase*38,r=2+phase*5
                        let puff=Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*1.7))
                        let opacity=sin(phase*Double.pi)*0.42
                        context.fill(puff,with:.color(palette.paper.opacity(opacity)))
                        context.stroke(puff,with:.color(palette.ink.opacity(opacity*0.6)),lineWidth:0.45)
                    }
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
