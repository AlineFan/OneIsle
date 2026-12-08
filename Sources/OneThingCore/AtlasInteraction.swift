import Foundation

enum AtlasPanelInteraction {
    static func nextGoal(after id:UUID?,goals:[AtlasGoal])->UUID? {
        let ids:[UUID?]=[nil]+goals.map{Optional($0.id)}
        return ids[((ids.firstIndex(of:id) ?? 0)+1)%ids.count]
    }
    static func waystations()->[AtlasMilestone] {
        zip([L("启程驿站"),L("中途营地"),L("冲刺隘口")],[0.25,0.5,0.75]).map{AtlasMilestone(title:$0,progress:$1)}
    }
}
struct AtlasViewport {
    let size:CGSize
    let zoom:Double
    let focus:AtlasPoint
    var scale:Double {max(size.width/960,size.height/600)*zoom}
    var offset:CGPoint {
        let center=zoom>1.01 ? focus:AtlasPoint(x:480,y:300)
        return CGPoint(x:size.width/2-center.x*scale,y:size.height/2-center.y*scale)
    }
    func screen(_ point:AtlasPoint)->CGPoint {CGPoint(x:point.x*scale+offset.x,y:point.y*scale+offset.y)}
    func world(_ point:CGPoint)->AtlasPoint {AtlasPoint(x:(point.x-offset.x)/scale,y:(point.y-offset.y)/scale)}
    static func pinLocation(_ point:AtlasPoint)->AtlasPoint {
        AtlasPoint(x:min(960*0.92,max(960*0.08,point.x)),y:min(600*0.88,max(600*0.14,point.y)))
    }
}
