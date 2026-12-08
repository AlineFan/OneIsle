import SwiftUI

struct CatSaucerView:View {
    let state:FocusAppState
    var night=false
    var fixedTime:Double?
    var renderScale:Double=1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body:some View {
        Group {
            if let fixedTime {art(time:fixedTime)}
            else {TimelineView(.animation(minimumInterval:0.125,paused:reduceMotion || state == .paused)){timeline in
                art(time:reduceMotion || state == .paused ? 0:timeline.date.timeIntervalSinceReferenceDate)
            }}
        }.accessibilityElement(children:.ignore).accessibilityLabel(L("小猫驾驶的 Little City 飞碟")).allowsHitTesting(false)
    }
    private func art(time t:Double)->some View {
            Canvas { context,_ in
                context.scaleBy(x:renderScale,y:renderScale)
                let bob=sin(t*2.4)*1.1,center=CGPoint(x:30,y:27+bob)
                if state == .focusing || state == .overtime {
                    var beam=Path();beam.move(to:CGPoint(x:24,y:32));beam.addLine(to:CGPoint(x:16,y:42));beam.addLine(to:CGPoint(x:44,y:42));beam.addLine(to:CGPoint(x:36,y:32));beam.closeSubpath()
                    context.fill(beam,with:.linearGradient(Gradient(colors:[Theme.color(hex:0x2FD3CF).opacity(0.35),.clear]),startPoint:CGPoint(x:30,y:32),endPoint:CGPoint(x:30,y:42)))
                }
                LittleCityArt.draw("saucer",at:center,night:night,context:&context)
                LittleCityArt.draw(Int(t*8)%2==0 ? "lights0":"lights1",at:center,night:night,context:&context)
                LittleCityArt.draw("dome",at:center,night:night,context:&context)
                // Keep the pilot legible at the panel's native size, in front of the glass tint.
                LittleCityArt.draw("cat",at:CGPoint(x:center.x,y:center.y+12),unit:56,context:&context)
            }.frame(width:60*renderScale,height:42*renderScale)
    }
}
