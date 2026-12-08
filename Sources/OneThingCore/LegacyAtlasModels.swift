import Foundation

struct AtlasMilestone: Identifiable, Codable, Equatable {
    var id=UUID()
    var title:String
    var progress:Double
}
struct AtlasFootprint: Identifiable {
    let id:UUID
    let title:String
    let progress:Double
    let date:Date
    struct Cluster { var progress:Double; var count:Int; var ids:[UUID] }
    static func cluster(_ items:[Self],route:AtlasRoute,zoom:Double)->[Cluster] {
        var result:[Cluster]=[]
        for item in items.sorted(by:{$0.progress<$1.progress}) {
            if let previous=result.last,route.point(at:previous.progress).distance(to:route.point(at:item.progress))*zoom<12 {
                result[result.count-1].count+=1;result[result.count-1].ids.append(item.id)
            } else { result.append(Cluster(progress:item.progress,count:1,ids:[item.id])) }
        }
        return result
    }
}
