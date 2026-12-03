import SwiftUI

// Shared vector contours and seven-color layers from the previously approved trees.
enum ReferenceTreeArt {
    static func fits(at p:CGPoint,in land:Path)->Bool {
        CGPath(rect:CGRect(x:p.x-21,y:p.y-56,width:43,height:63),transform:nil).subtracting(land.cgPath).isEmpty
    }
    struct Layer:Decodable {let color:[Double];let paths:[[[Double]]]}
    struct Tree:Decodable {let width:Double,height:Double;let outline:[[Double]];let layers:[Layer]}
    static let trees:[String:Tree] = {
        let url:URL?
        if let bundled=Bundle.main.url(forResource:"reference-trees",withExtension:"json") {url=bundled}
        else {
            #if SWIFT_PACKAGE
            url=Bundle.module.url(forResource:"reference-trees",withExtension:"json")
            #else
            url=URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("Sources/OneThingCore/Resources/reference-trees.json")
            #endif
        }
        guard let url,let data=try? Data(contentsOf:url),let value=try? JSONDecoder().decode([String:Tree].self,from:data) else{return [:]}
        return value
    }()
    private static func path(_ polygons:[[[Double]]])->Path {
        Path {p in for points in polygons {guard let first=points.first else{continue};p.move(to:CGPoint(x:first[0],y:first[1]));for v in points.dropFirst(){p.addLine(to:CGPoint(x:v[0],y:v[1]))};p.closeSubpath()}}
    }
    static func draw(at point:CGPoint,pine:Bool,night:Bool,context:inout GraphicsContext) {
        guard let tree=trees[pine ? "pine":"oak"] else{return}
        var c=context
        c.translateBy(x:point.x,y:point.y)
        for layer in tree.layers {
            let rgb=layer.color
            let color=Color(red:rgb[0]/255*(night ? 0.58:1),green:rgb[1]/255*(night ? 0.66:1),blue:rgb[2]/255*(night ? 0.72:1))
            c.fill(path(layer.paths),with:.color(color))
        }
        let outline=path([tree.outline])
        c.stroke(outline,with:.color(AtlasPalette(night:night).ink.opacity(0.65)),style:StrokeStyle(lineWidth:0.55,lineJoin:.round))
    }
}
