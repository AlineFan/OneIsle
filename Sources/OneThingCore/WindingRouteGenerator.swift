import Foundation

struct AtlasPoint: Codable, Equatable, Hashable {
    var x: Double
    var y: Double
    var cgPoint: CGPoint { CGPoint(x: x, y: y) }
    func distance(to p: Self) -> Double { hypot(x - p.x, y - p.y) }
    static func mix(_ a: Self, _ b: Self, _ t: Double) -> Self {
        Self(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }
}

enum AtlasThemeMode: String, Codable, CaseIterable { case day, night }

struct SeededRNG: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    static func seed(_ id: UUID) -> UInt64 {
        id.uuidString.utf8.reduce(14695981039346656037) { ($0 ^ UInt64($1)) &* 1099511628211 }
    }
}

struct AtlasTerrain {
    static let width = 960.0
    static let height = 600.0
    let origin = AtlasPoint(x: 270, y: 290)
    private var geography: AtlasGeography { .shared }
    func inBounds(_ p: AtlasPoint) -> Bool { p.x >= 0 && p.x <= Self.width && p.y >= 0 && p.y <= Self.height }
    func isWater(_ p: AtlasPoint) -> Bool { !geography.isLand(p) }
    func isBridge(_ p: AtlasPoint) -> Bool { geography.onBridge(p) }
    func canWalk(_ p: AtlasPoint) -> Bool { inBounds(p) && (!isWater(p) || isBridge(p)) }
    func cost(_ p: AtlasPoint) -> Double {
        guard canWalk(p) else { return .infinity }
        if isBridge(p) { return 1.2 }
        return (pow((p.x - 490) / 150, 2) + pow((p.y - 125) / 60, 2) < 1) ? 3.5 : 1
    }
    func clearSegment(_ a: AtlasPoint, _ b: AtlasPoint) -> Bool {
        let steps = max(1, Int(ceil(a.distance(to: b) / 2)))
        return (0...steps).allSatisfy { canWalk(.mix(a, b, Double($0) / Double(steps))) }
    }
}

struct AtlasRoute: Codable, Equatable {
    // Equally spaced samples provide constant-time arc-length lookup.
    let samples: [AtlasPoint]
    var length: Double { zip(samples, samples.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) } }
    func point(at progress: Double) -> AtlasPoint {
        guard let first = samples.first else { return AtlasPoint(x: 0, y: 0) }
        guard samples.count > 1 else { return first }
        let index = min(1, max(0, progress)) * Double(samples.count - 1)
        let lo = min(samples.count - 2, Int(index))
        return .mix(samples[lo], samples[lo + 1], index - Double(lo))
    }
    func angle(at progress: Double) -> Double {
        let a = point(at: progress - 0.001), b = point(at: progress + 0.001)
        return atan2(b.y - a.y, b.x - a.x)
    }
}

enum RouteError: LocalizedError {
    case unreachable
    var errorDescription: String? { L("这个落点暂时没有可通行的路线，请选择另一处陆地。") }
}

struct WindingRouteGenerator {
    let terrain: AtlasTerrain
    init(terrain: AtlasTerrain = AtlasTerrain()) { self.terrain = terrain }
    private let columns = 120, rows = 75, cell = 8.0
    private func point(_ index: Int) -> AtlasPoint { AtlasPoint(x: Double(index % columns) * cell + cell / 2, y: Double(index / columns) * cell + cell / 2) }
    func nearestLand(to p: AtlasPoint) throws -> AtlasPoint {
        guard terrain.inBounds(p) else { throw RouteError.unreachable }
        if terrain.canWalk(p) { return p }
        guard let index = (0..<(columns * rows)).filter({ terrain.canWalk(point($0)) }).min(by: { point($0).distance(to: p) < point($1).distance(to: p) }) else { throw RouteError.unreachable }
        return point(index)
    }
    private func closestCell(to p: AtlasPoint) throws -> Int {
        guard let index = (0..<(columns * rows)).filter({ terrain.canWalk(point($0)) && terrain.clearSegment(p, point($0)) }).min(by: { point($0).distance(to: p) < point($1).distance(to: p) }) else { throw RouteError.unreachable }
        return index
    }
    func generate(from start: AtlasPoint, to destination: AtlasPoint, seed: UInt64) throws -> AtlasRoute {
        let a = try nearestLand(to: start), b = try nearestLand(to: destination)
        if a.distance(to: b) < 0.001 { return AtlasRoute(samples: [a]) }
        let first = try closestCell(to: a), last = try closestCell(to: b)
        var open = MinHeap(), distances = [Double](repeating: .infinity, count: columns * rows)
        var parents = [Int](repeating: -1, count: columns * rows)
        distances[first] = 0
        open.push(index: first, priority: point(first).distance(to: b), distance: 0)
        while let node = open.pop() {
            if node.distance > distances[node.index] { continue }
            if node.index == last { break }
            let x = node.index % columns, y = node.index / columns, current = point(node.index)
            for dy in -1...1 { for dx in -1...1 where dx != 0 || dy != 0 {
                let nx = x + dx, ny = y + dy
                guard nx >= 0, nx < columns, ny >= 0, ny < rows else { continue }
                let next = ny * columns + nx, target = point(next)
                guard terrain.clearSegment(current, target) else { continue }
                let organic = 1 + 1.6 * (Self.noise(x: target.x / 85, y: target.y / 85, seed: seed) + 1)
                let cost = node.distance + current.distance(to: target) * terrain.cost(target) * organic
                if cost < distances[next] {
                    distances[next] = cost; parents[next] = node.index
                    open.push(index: next, priority: cost + target.distance(to: b), distance: cost)
                }
            } }
        }
        guard distances[last].isFinite else { throw RouteError.unreachable }
        var chain = [b], cursor = last
        while cursor != first { chain.append(point(cursor)); cursor = parents[cursor]; if cursor < 0 { throw RouteError.unreachable } }
        chain.append(point(first)); chain.append(a); chain.reverse()
        chain = chain.enumerated().filter { $0.offset == 0 || $0.element.distance(to: chain[$0.offset - 1]) > 0.001 }.map(\.element)
        let reduced = simplify(chain, epsilon: 3)
        let curve = smooth(organic(reduced,seed:seed))
        let safe = zip(curve, curve.dropFirst()).allSatisfy { terrain.clearSegment($0, $1) } ? curve : chain
        return AtlasRoute(samples: resample(safe, count: 4097))
    }
    // Pin placement also accepts decorative islands: choose the nearest reachable shore.
    func generateReachable(from start:AtlasPoint,to destination:AtlasPoint,seed:UInt64) throws -> AtlasRoute {
        do {return try generate(from:start,to:destination,seed:seed)} catch RouteError.unreachable {
            guard terrain.inBounds(destination) else {throw RouteError.unreachable}
            let origin=try nearestLand(to:start),first=try closestCell(to:origin)
            var queue=[first],visited=Set([first]),cursor=0
            while cursor<queue.count {
                let index=queue[cursor];cursor+=1
                let x=index%columns,y=index/columns
                for dy in -1...1 {for dx in -1...1 where dx != 0 || dy != 0 {
                    let nx=x+dx,ny=y+dy
                    guard nx>=0,nx<columns,ny>=0,ny<rows else {continue}
                    let next=ny*columns+nx
                    if !visited.contains(next) && terrain.clearSegment(point(index),point(next)) {visited.insert(next);queue.append(next)}
                }}
            }
            guard let nearest=queue.min(by:{point($0).distance(to:destination)<point($1).distance(to:destination)}) else {throw RouteError.unreachable}
            return try generate(from:origin,to:point(nearest),seed:seed)
        }
    }
    private func simplify(_ points: [AtlasPoint], epsilon: Double) -> [AtlasPoint] {
        guard points.count > 2, let a = points.first, let b = points.last else { return points }
        let dx = b.x - a.x, dy = b.y - a.y, denominator = max(0.0001, dx * dx + dy * dy)
        let candidate = (1..<(points.count - 1)).map { i -> (Int, Double) in
            let t = min(1, max(0, ((points[i].x - a.x) * dx + (points[i].y - a.y) * dy) / denominator))
            return (i, points[i].distance(to: .mix(a, b, t)))
        }.max { $0.1 < $1.1 }!
        if candidate.1 <= epsilon && terrain.clearSegment(a, b) { return [a, b] }
        return Array(simplify(Array(points[...candidate.0]), epsilon: epsilon).dropLast()) + simplify(Array(points[candidate.0...]), epsilon: epsilon)
    }
    private func organic(_ points:[AtlasPoint],seed:UInt64)->[AtlasPoint] {
        var result=[points[0]]
        for i in 1..<points.count {
            let a=points[i-1],b=points[i],length=a.distance(to:b),count=max(1,Int(length/18))
            var candidate:[AtlasPoint]=[]
            for j in 1...count {
                let t=Double(j)/Double(count),base=AtlasPoint.mix(a,b,t)
                let offset=sin(t * .pi)*Self.noise(x:base.x/65,y:base.y/65,seed:seed)*25
                candidate.append(AtlasPoint(x:base.x-(b.y-a.y)/max(1,length)*offset,y:base.y+(b.x-a.x)/max(1,length)*offset))
            }
            let sequence=[a]+candidate
            if zip(sequence,sequence.dropFirst()).allSatisfy({terrain.clearSegment($0,$1)}) {result += candidate} else {result.append(b)}
        }
        return result
    }
    private func smooth(_ p: [AtlasPoint]) -> [AtlasPoint] {
        guard p.count > 2 else { return p }
        var output: [AtlasPoint] = [p[0]]
        for i in 0..<(p.count - 1) {
            let a = p[max(0, i - 1)], b = p[i], c = p[i + 1], d = p[min(p.count - 1, i + 2)]
            var segment=[b]
            for step in 1...12 {
                let t = Double(step) / 12, t2 = t * t, t3 = t2 * t
                func value(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double { 0.5 * ((2*b) + (-a+c)*t + (2*a-5*b+4*c-d)*t2 + (-a+3*b-3*c+d)*t3) }
                segment.append(AtlasPoint(x: value(a.x,b.x,c.x,d.x), y: value(a.y,b.y,c.y,d.y)))
            }
            if zip(segment,segment.dropFirst()).allSatisfy({terrain.clearSegment($0,$1)}) {output += segment.dropFirst()} else {output.append(c)}
        }
        return output
    }
    private func resample(_ p: [AtlasPoint], count: Int) -> [AtlasPoint] {
        var lengths = [0.0]
        for i in 1..<p.count { lengths.append(lengths.last! + p[i-1].distance(to: p[i])) }
        let total = lengths.last!, step = total / Double(count - 1)
        var cursor = 1
        return (0..<count).map { i in
            let target = Double(i) * step
            while cursor < p.count - 1 && lengths[cursor] < target { cursor += 1 }
            let t = (target - lengths[cursor-1]) / max(0.000001, lengths[cursor] - lengths[cursor-1])
            return .mix(p[cursor-1], p[cursor], t)
        }
    }
    // Seeded gradient Perlin noise, stable in world coordinates.
    static func noise(x: Double, y: Double, seed: UInt64) -> Double {
        let ix = Int(floor(x)), iy = Int(floor(y)), fx = x - floor(x), fy = y - floor(y)
        func fade(_ t: Double) -> Double { t*t*t*(t*(t*6-15)+10) }
        func dot(_ a: Int, _ b: Int, _ dx: Double, _ dy: Double) -> Double {
            var rng = SeededRNG(seed: seed ^ (UInt64(bitPattern: Int64(a)) &* 73856093) ^ (UInt64(bitPattern: Int64(b)) &* 19349663))
            let angle = rng.unit() * .pi * 2
            return cos(angle) * dx + sin(angle) * dy
        }
        let u = fade(fx), v = fade(fy)
        let a = dot(ix,iy,fx,fy), b = dot(ix+1,iy,fx-1,fy), c = dot(ix,iy+1,fx,fy-1), d = dot(ix+1,iy+1,fx-1,fy-1)
        return (a + (b-a)*u) * (1-v) + (c + (d-c)*u) * v
    }
}

struct MinHeap {
    struct Entry { let index: Int; let priority: Double; let distance: Double }
    private var entries: [Entry] = []
    mutating func push(index: Int, priority: Double, distance: Double) {
        entries.append(Entry(index: index, priority: priority, distance: distance))
        var i = entries.count - 1
        while i > 0 { let p = (i - 1) / 2; if entries[p].priority <= entries[i].priority { break }; entries.swapAt(p,i); i = p }
    }
    mutating func pop() -> Entry? {
        guard !entries.isEmpty else { return nil }
        if entries.count == 1 { return entries.removeLast() }
        let result = entries[0]; entries[0] = entries.removeLast(); var i = 0
        while i * 2 + 1 < entries.count {
            var child = i * 2 + 1
            if child + 1 < entries.count && entries[child+1].priority < entries[child].priority { child += 1 }
            if entries[i].priority <= entries[child].priority { break }; entries.swapAt(i,child); i = child
        }
        return result
    }
}
