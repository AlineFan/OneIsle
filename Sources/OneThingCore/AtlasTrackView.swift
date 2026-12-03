import SwiftUI

struct AtlasTrackView:View {
    let theme:AtlasThemeMode
    let state:FocusAppState
    let progress:Double
    var height:CGFloat=44
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body:some View {
        let night=theme == .night
        GeometryReader { geometry in
            let x=state == .idle ? 8:8+max(0,geometry.size.width-68)*min(1,max(0,progress))
            TimelineView(.animation(minimumInterval:0.21,paused:reduceMotion || state == .paused)) { timeline in
                let frame=reduceMotion ? 0:Int(timeline.date.timeIntervalSinceReferenceDate/0.21)
                ZStack(alignment:.topLeading){
                    LinearGradient(colors:(night ? [0x101824,0x1B2A3C]:[0xE4ECE5,0xF3ECDC,0xDEE5C5]).map{Theme.color(hex:UInt32($0))},startPoint:.top,endPoint:.bottom)
                    Canvas {c,size in
                        var hill=Path();hill.move(to:CGPoint(x:0,y:height));hill.addLine(to:CGPoint(x:0,y:height-8))
                        hill.addQuadCurve(to:CGPoint(x:size.width*0.58,y:height-9),control:CGPoint(x:size.width*0.3,y:height-15))
                        hill.addQuadCurve(to:CGPoint(x:size.width,y:height-11),control:CGPoint(x:size.width*0.82,y:height-4));hill.addLine(to:CGPoint(x:size.width,y:height));hill.closeSubpath()
                        c.fill(hill,with:.color(Theme.color(hex:night ? 0x192E2B:0xC9D79E)))
                        if night {for i in 0..<7 {c.fill(Path(CGRect(x:Double(i)*size.width/7+8,y:Double((i*7)%16)+4,width:2,height:2)),with:.color(.white.opacity(0.45)))}}
                        if state != .idle {
                            let colors:[UInt32]=night ? [0xFF6154,0xFFA838,0xFFE252,0x52D678,0x68D4FF,0xC982FF]:[0xD6563E,0xE39038,0xE8C24A,0x62A85C,0x5695C2,0x9B6FB5]
                            let wave=state == .focusing || state == .overtime ? frame%2:0
                            for (i,sx) in stride(from:0.0,to:x+6,by:11).enumerated(){for (k,color) in colors.enumerated(){
                                c.fill(Path(CGRect(x:sx,y:(height-18)/2+2+Double(k*3)+Double((i+wave)%2==0 ? -1:1),width:min(11,x+6-sx),height:3)),with:.color(Theme.color(hex:color).opacity(state == .paused ? 0.28:(night ? 0.88:0.82))))
                            }}
                        }
                    }
                    PixelCatUFOView(state:state).scaleEffect(0.86).position(x:x+26,y:height/2)
                }
            }
        }.frame(height:height).clipShape(RoundedRectangle(cornerRadius:14)).overlay(RoundedRectangle(cornerRadius:14).strokeBorder(AtlasUIColors(night:night).borderHover,lineWidth:0.5))
    }
}
