import SwiftUI

/// A tall clock tower reserved for goals; achievement buildings keep their own silhouettes.
enum GoalTowerArt {
    static let bounds=CGRect(x:-14,y:-59,width:29,height:67)
    static func draw(at point:CGPoint,progress:Double,context:inout GraphicsContext,palette:AtlasPalette){
        var c=context;c.translateBy(x:point.x,y:point.y);c.scaleBy(x:0.6,y:0.6)
        let ink=palette.ink.opacity(0.85)
        func polygon(_ points:[CGPoint])->Path {
            var p=Path();p.addLines(points);p.closeSubpath();return p
        }
        func face(_ points:[CGPoint],_ color:Color){
            let p=polygon(points);c.fill(p,with:.color(color));c.stroke(p,with:.color(ink),lineWidth:0.7)
        }
        c.fill(Path(ellipseIn:CGRect(x:-23,y:-5,width:46,height:14)),with:.color(palette.ink.opacity(0.12)))
        face([CGPoint(x:-20,y:-8),CGPoint(x:3,y:3),CGPoint(x:21,y:-8),CGPoint(x:-2,y:-19)],palette.paper)
        face([CGPoint(x:-17,y:-8),CGPoint(x:3,y:1),CGPoint(x:3,y:-51),CGPoint(x:-17,y:-60)],Theme.color(hex:palette.night ? 0x697064:0xD8C99E))
        face([CGPoint(x:3,y:1),CGPoint(x:18,y:-8),CGPoint(x:18,y:-60),CGPoint(x:3,y:-51)],Theme.color(hex:palette.night ? 0x485749:0xB8AD87))
        // Masonry courses follow the same perspective as the walls.
        for y in stride(from:-55.0,through:-10.0,by:5) {
            var course=Path();course.move(to:CGPoint(x:-17,y:y));course.addLine(to:CGPoint(x:3,y:y+9));course.addLine(to:CGPoint(x:18,y:y))
            c.stroke(course,with:.color(ink.opacity(0.45)),lineWidth:0.35)
        }
        for y in [-33.0,-19.0] {
            face([CGPoint(x:-9,y:y),CGPoint(x:-5,y:y+2),CGPoint(x:-5,y:y+9),CGPoint(x:-9,y:y+7)],palette.ink)
            face([CGPoint(x:9,y:y+3),CGPoint(x:12,y:y+1),CGPoint(x:12,y:y+8),CGPoint(x:9,y:y+10)],palette.ink)
        }
        face([CGPoint(x:-4,y:-9),CGPoint(x:1,y:-7),CGPoint(x:1,y:0),CGPoint(x:-4,y:-2)],palette.ink)
        let roof=Theme.color(hex:palette.night ? 0x42697C:0x467A98)
        face([CGPoint(x:-20,y:-60),CGPoint(x:3,y:-50),CGPoint(x:-1,y:-82)],roof)
        face([CGPoint(x:3,y:-50),CGPoint(x:21,y:-60),CGPoint(x:-1,y:-82)],Theme.color(hex:palette.night ? 0x304D60:0x345B72))
        for i in 1...6 {
            let t=Double(i)/7
            var seam=Path();seam.move(to:CGPoint(x:-1,y:-82));seam.addLine(to:CGPoint(x:-20+23*t,y:-60+10*t))
            c.stroke(seam,with:.color(ink.opacity(0.6)),lineWidth:0.4)
        }
        let clock=Path(ellipseIn:CGRect(x:-12,y:-49,width:11,height:13))
        c.fill(clock,with:.color(Theme.color(hex:progress>=1 ? 0xE9BD55:0xF2E3B7)));c.stroke(clock,with:.color(ink),lineWidth:0.7)
        var hands=Path();hands.move(to:CGPoint(x:-6.5,y:-47));hands.addLine(to:CGPoint(x:-6.5,y:-42.5));hands.addLine(to:CGPoint(x:-3,y:-41))
        c.stroke(hands,with:.color(ink),lineWidth:0.8)
        var pole=Path();pole.move(to:CGPoint(x:-1,y:-81));pole.addLine(to:CGPoint(x:-1,y:-97))
        c.stroke(pole,with:.color(ink),lineWidth:0.8)
        face([CGPoint(x:-1,y:-96),CGPoint(x:15,y:-92),CGPoint(x:-1,y:-87)],Theme.color(hex:progress>=1 ? 0xDDAE43:0xC65038))
        c.stroke(Path(ellipseIn:CGRect(x:-22,y:5,width:44,height:9)),with:.color(ink.opacity(0.3)),lineWidth:0.8)
    }
}
