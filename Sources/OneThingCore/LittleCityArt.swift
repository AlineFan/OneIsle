import AppKit
import SwiftUI

// Geometry exported from littlecity.io (MIT), retaining its walls, roofs and openings.
// Runtime rendering is native; no web engine, analytics or upstream game code runs in the app.
enum LittleCityArt {
    struct Mesh:Decodable {let position:[Double],normal:[Double],color:[Double],pattern:[Int],ink:[Int]}
    struct Rendered {let image:NSImage;let bounds:CGRect}
    static let meshes:[String:Mesh] = {
        let url:URL?
        if let bundled=Bundle.main.url(forResource:"littlecity-buildings",withExtension:"json") {url=bundled}
        else {
            #if SWIFT_PACKAGE
            url=Bundle.module.url(forResource:"littlecity-buildings",withExtension:"json")
            #else
            url=URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("Sources/OneThingCore/Resources/littlecity-buildings.json")
            #endif
        }
        guard let url,let data=try? Data(contentsOf:url),let models=try? JSONDecoder().decode([String:Mesh].self,from:data) else{return [:]}
        return models
    }()
    private static var cache:[String:Rendered]=[:]
    private static var spriteCache:[String:Rendered?]=[:]
    /// Transparent PNG sprites rendered by the upstream Almanac pipeline (tools/sprite), day and night.
    /// Anchors come from anchors.json: the recipe's centre column at ground level, as picture fractions.
    private static let spriteAnchors:[String:[Double]] = {
        #if SWIFT_PACKAGE
        let url=Bundle.module.url(forResource:"lc-anchors",withExtension:"json") ?? Bundle.main.url(forResource:"lc-anchors",withExtension:"json")
        #else
        let url=Bundle.main.url(forResource:"lc-anchors",withExtension:"json")
        #endif
        let path=url?.path ?? FileManager.default.currentDirectoryPath+"/Sources/OneThingCore/Resources/lc-anchors.json"
        guard let data=try? Data(contentsOf:URL(fileURLWithPath:path)),let table=try? JSONDecoder().decode([String:[Double]].self,from:data) else{return [:]}
        return table
    }()
    /// Mesh names that have an upstream Almanac sprite; everything else keeps the mesh renderer.
    static let spriteIDs:[String:String]=[
        "cottage":"sprite-cottage","barn":"sprite-barn","lighthouse":"lighthouse",
        "tower":"folly-tower","hall":"town-hall",
    ]
    /// Drawn height in points at unit 22; other units scale proportionally.
    static let spriteHeights:[String:Double]=[
        "cottage":52,"barn":50,"lighthouse":62,"tower":56,"hall":54,
    ]
    static func sprite(_ name:String,night:Bool)->Rendered? {
        guard let id=spriteIDs[name] else{return nil}
        let key="\(id)-\(night ? "night":"day")"
        if let cached=spriteCache[key] {return cached}
        func load(_ bundle:Bundle?)->Rendered? {
            guard let url=bundle?.url(forResource:"lc-\(key)",withExtension:"png"),let image=NSImage(contentsOf:url) else{return nil}
            var rect=CGRect(origin:.zero,size:image.size)
            guard image.cgImage(forProposedRect:&rect,context:nil,hints:nil) != nil else{return nil}
            let anchor=spriteAnchors[key] ?? [0.5,0.9]
            return Rendered(image:image,bounds:CGRect(x:-image.size.width*anchor[0],y:-image.size.height*anchor[1],width:image.size.width,height:image.size.height))
        }
        #if SWIFT_PACKAGE
        var result=load(Bundle.module) ?? load(Bundle.main)
        #else
        var result=load(Bundle.main)
        #endif
        if result == nil,let image=NSImage(contentsOfFile:FileManager.default.currentDirectoryPath+"/Sources/OneThingCore/Resources/lc-\(key).png") {
            var rect=CGRect(origin:.zero,size:image.size)
            if image.cgImage(forProposedRect:&rect,context:nil,hints:nil) != nil {
                let anchor=spriteAnchors[key] ?? [0.5,0.9]
                result=Rendered(image:image,bounds:CGRect(x:-image.size.width*anchor[0],y:-image.size.height*anchor[1],width:image.size.width,height:image.size.height))
            }
        }
        spriteCache[key]=result
        return result
    }
    static func draw(_ name:String,at point:CGPoint,rotation:Int=0,roof:UInt32?=nil,night:Bool=false,unit:Double=22,context:inout GraphicsContext){
        if let sprite=sprite(name,night:night) {
            let scale=(spriteHeights[name] ?? 48)*(unit/22)/sprite.image.size.height
            context.draw(Image(nsImage:sprite.image),in:CGRect(x:point.x+sprite.bounds.minX*scale,y:point.y+sprite.bounds.minY*scale,width:sprite.bounds.width*scale,height:sprite.bounds.height*scale))
            return
        }
        guard let art=render(name,rotation:rotation,roof:roof,night:night) else{return}
        let scale=unit/22
        context.draw(Image(nsImage:art.image),in:CGRect(x:point.x+art.bounds.minX*scale,y:point.y+art.bounds.minY*scale,width:art.bounds.width*scale,height:art.bounds.height*scale))
    }
    static func render(_ name:String,rotation:Int=0,roof:UInt32?=nil,night:Bool=false)->Rendered? {
        let key="\(name)-\(rotation%4)-\(roof ?? 0)-\(night)"
        if let art=cache[key] {return art}
        guard let mesh=meshes[name] else{return nil}
        let isBuilding=["cottage","townhouse","tallhouse","longhouse","hall","tower"].contains(name)
        func elevation(_ y:Double)->Double {y}
        let angle=(name=="cat" ? 0:Double.pi/4)+Double(rotation%4)*Double.pi/2,cosine=cos(angle),sine=sin(angle)
        func project(_ i:Int)->CGPoint {
            let x=mesh.position[i*3],y=mesh.position[i*3+1],z=mesh.position[i*3+2]
            return CGPoint(x:(x*cosine-z*sine)*22,y:((x*sine+z*cosine)*0.58-elevation(y)*0.9)*22)
        }
        func depth(_ i:Int)->Double {(mesh.position[i*3]*sine+mesh.position[i*3+2]*cosine)*0.9+mesh.position[i*3+1]*0.58}
        let vertices=(0..<mesh.pattern.count).map(project)
        let left=floor(vertices.map(\.x).min()!-2),top=floor(vertices.map(\.y).min()!-2)
        let bounds=CGRect(x:left,y:top,width:ceil(vertices.map(\.x).max()!-left+2),height:ceil(vertices.map(\.y).max()!-top+2))
        let scale=4.0,w=Int(bounds.width*scale),h=Int(bounds.height*scale)
        guard let bitmap=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else{return nil}
        bitmap.translateBy(x:0,y:Double(h));bitmap.scaleBy(x:scale,y:-scale);bitmap.translateBy(x:-bounds.minX,y:-bounds.minY)
        bitmap.setLineJoin(.round);bitmap.setLineCap(.round)
        let faces=stride(from:0,to:mesh.pattern.count,by:3).filter{i in
            (0..<3).reduce(0.0){sum,j in sum+mesh.normal[(i+j)*3]*sine*0.9+mesh.normal[(i+j)*3+1]*0.58+mesh.normal[(i+j)*3+2]*cosine*0.9} > 0.001
        }.sorted{depth($0)+depth($0+1)+depth($0+2)<depth($1)+depth($1+1)+depth($1+2)}
        // Shared coplanar triangles of the same ink group have no diagonal seam.
        func vertexKey(_ i:Int)->String {(0..<3).map{String(Int((mesh.position[i*3+$0]*10000).rounded()))}.joined(separator:",")}
        func edgeKey(_ a:Int,_ b:Int)->String {[vertexKey(a),vertexKey(b)].sorted().joined(separator:"/")}
        var edges:[String:[Int]]=[:]
        for i in faces {for j in 0..<3 {edges[edgeKey(i+j,i+(j+1)%3),default:[]].append(i)}}
        for i in faces {
            let pattern=mesh.pattern[i]%32
            var rgb=(0..<3).map{mesh.color[i*3+$0]/255}
            if let roof,pattern==2 || pattern==15 {rgb=[Double(roof>>16&255)/255,Double(roof>>8&255)/255,Double(roof&255)/255]}
            let illumination=pattern==25 ? 1:0.82+0.18*max(0,mesh.normal[i*3+1]*0.8-mesh.normal[i*3]*0.2+mesh.normal[i*3+2]*0.35)
            if night && pattern != 25 {rgb=rgb.enumerated().map{ $0.element * [0.42,0.5,0.6][$0.offset] }}
            let path=CGMutablePath();path.move(to:vertices[i]);path.addLine(to:vertices[i+1]);path.addLine(to:vertices[i+2]);path.closeSubpath()
            let alpha=name=="dome" ? 0.24:1.0
            bitmap.setShouldAntialias(false)
            bitmap.setFillColor(CGColor(red:rgb[0]*illumination,green:rgb[1]*illumination,blue:rgb[2]*illumination,alpha:alpha));bitmap.addPath(path);bitmap.fillPath();bitmap.setShouldAntialias(true)
            if [2,4,6,15,16].contains(pattern) {
                bitmap.saveGState();bitmap.addPath(path);bitmap.clip()
                bitmap.setStrokeColor(CGColor(gray:night ? 0.72:0.2,alpha:0.5));bitmap.setLineWidth(0.28)
                let nx=abs(mesh.normal[i*3]),nz=abs(mesh.normal[i*3+2])
                let axis=nx>nz ? 2:0
                let values=(0..<3).map{j in
                    pattern==2 || pattern==15 ? mesh.position[(i+j)*3+axis]:mesh.position[(i+j)*3+1]+mesh.position[(i+j)*3+axis]*0.7
                }
                let lo=values.min()!,hi=values.max()!,step=pattern==2 ? 0.12:0.14
                for level in stride(from:ceil(lo/step)*step,through:hi,by:step) {
                    var hits:[CGPoint]=[]
                    for j in 0..<3 {
                        let k=(j+1)%3,a=values[j],b=values[k]
                        if (a<level) != (b<level) {
                            let t=(level-a)/(b-a),p=vertices[i+j],q=vertices[i+k]
                            hits.append(CGPoint(x:p.x+(q.x-p.x)*t,y:p.y+(q.y-p.y)*t))
                        }
                    }
                    if hits.count==2 {bitmap.move(to:hits[0]);bitmap.addLine(to:hits[1]);bitmap.strokePath()}
                }
                bitmap.restoreGState()
            }
            if name=="dome" {continue}
            bitmap.setStrokeColor(CGColor(red:night ? 0.56:0.23,green:night ? 0.64:0.19,blue:night ? 0.64:0.16,alpha:0.7));bitmap.setLineWidth(0.36)
            for j in 0..<3 {
                let a=i+j,b=i+(j+1)%3,neighbors=edges[edgeKey(a,b)] ?? []
                let seam=neighbors.count==1 || neighbors.contains{n in mesh.ink[n] != mesh.ink[i] || (isBuilding && (0..<3).reduce(0.0){$0+mesh.normal[n*3+$1]*mesh.normal[i*3+$1]}<0.85)}
                if seam {bitmap.move(to:vertices[a]);bitmap.addLine(to:vertices[b]);bitmap.strokePath()}
            }
        }
        guard let image=bitmap.makeImage() else{return nil}
        let result=Rendered(image:NSImage(cgImage:image,size:bounds.size),bounds:bounds)
        cache[key]=result;return result
    }
}
