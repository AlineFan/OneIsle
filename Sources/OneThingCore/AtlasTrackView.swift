import SwiftUI

struct AtlasTrackView:View {
    let theme:AtlasThemeMode
    let state:FocusAppState
    let progress:Double
    var height:CGFloat=44
    var cornerRadius:CGFloat=14
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body:some View {
        let night=theme == .night
        GeometryReader { geometry in
            let x=state == .idle ? 8:8+max(0,geometry.size.width-68)*min(1,max(0,progress))
            TimelineView(.animation(minimumInterval:0.21,paused:reduceMotion || state == .paused)) { timeline in
                let frame=reduceMotion ? 0:Int(timeline.date.timeIntervalSinceReferenceDate/0.21)
                ZStack(alignment:.topLeading){
                    LinearGradient(colors:(night ? [0x172B43,0x314D65]:[0xDDEDF0,0xF2F1DF]).map{Theme.color(hex:UInt32($0))},startPoint:.top,endPoint:.bottom)
                    Canvas {c,size in
                        let horizon=height*0.38
                        var sea=Path();sea.move(to:CGPoint(x:0,y:horizon))
                        sea.addQuadCurve(to:CGPoint(x:size.width,y:horizon+1),control:CGPoint(x:size.width*0.55,y:horizon-1))
                        sea.addLine(to:CGPoint(x:size.width,y:height));sea.addLine(to:CGPoint(x:0,y:height));sea.closeSubpath()
                        c.fill(sea,with:.linearGradient(Gradient(colors:[Theme.color(hex:night ? 0x395F78:0xA6D3E8),Theme.color(hex:night ? 0x233F57:0x7EBBD5)]),startPoint:CGPoint(x:0,y:horizon),endPoint:CGPoint(x:0,y:height)))
                        // Small broken pencil marks follow the sea, with a quiet lateral current.
                        let drift=Double(frame%120)/120*14
                        for row in 0..<4 {for column in 0..<Int(size.width/18)+2 {
                            let sx=Double(column)*18+Double((row*7)%13)-drift,sy=horizon+4+Double(row)*7
                            var wave=Path();wave.move(to:CGPoint(x:sx,y:sy));wave.addQuadCurve(to:CGPoint(x:sx+6,y:sy-0.2),control:CGPoint(x:sx+3,y:sy-1))
                            c.stroke(wave,with:.color(Theme.color(hex:night ? 0xA9C8D0:0xEDF5EE).opacity(0.6)),style:StrokeStyle(lineWidth:0.55,lineCap:.round))
                        }}
                        var grain=SeededRNG(seed:71)
                        for _ in 0..<900 {
                            let p=CGRect(x:grain.unit()*size.width,y:grain.unit()*height,width:0.5,height:0.35)
                            c.fill(Path(p),with:.color(Theme.color(hex:night ? 0xCAE1E1:0x466A71).opacity(0.07)))
                        }
                        if night {
                            c.fill(Path(ellipseIn:CGRect(x:size.width-35,y:5,width:7,height:7)),with:.color(Theme.color(hex:0xF4EBC5)))
                            for i in 0..<9 {c.fill(Path(ellipseIn:CGRect(x:Double(i)*size.width/9+8,y:Double((i*7)%10)+3,width:0.8,height:0.8)),with:.color(.white.opacity(0.65)))}
                        }
                        if state != .idle {
                            let colors:[UInt32]=night ? [0xFF6154,0xFFA838,0xFFE252,0x52D678,0x68D4FF,0xC982FF]:[0xD6563E,0xE39038,0xE8C24A,0x62A85C,0x5695C2,0x9B6FB5]
                            for (k,color) in colors.enumerated(){
                                var trail=Path();let y=height*0.65+Double(k)*1.6
                                trail.move(to:CGPoint(x:0,y:y));trail.addCurve(to:CGPoint(x:x+10,y:y+1),control1:CGPoint(x:x*0.35,y:y-2),control2:CGPoint(x:x*0.7,y:y+3))
                                c.stroke(trail,with:.color(Theme.color(hex:color).opacity(state == .paused ? 0.2:0.48)),style:StrokeStyle(lineWidth:1.5,lineCap:.round))
                            }
                        }
                    }
                    CatSaucerView(state:state,night:night).scaleEffect(0.8).position(x:x+26,y:height/2)
                }
            }
        }.frame(height:height).clipShape(RoundedRectangle(cornerRadius:cornerRadius)).overlay(RoundedRectangle(cornerRadius:cornerRadius).strokeBorder(cornerRadius == 0 ? .clear:AtlasUIColors(night:night).borderHover,lineWidth:0.5))
    }
}
