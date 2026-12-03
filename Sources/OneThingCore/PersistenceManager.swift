import Foundation

struct PersistenceManager: PersistenceProtocol {
    let fileURL: URL

    init(fileURL: URL? = nil) throws {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            self.fileURL = try FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask,
                appropriateFor: nil, create: true
            ).appendingPathComponent("OneThing/data.json")
        }
    }

    func load() throws -> StoredData {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return StoredData()
        }
        let data = try JSONDecoder().decode(StoredData.self, from: Data(contentsOf: fileURL))
        guard data.tasks.allSatisfy({ !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.plannedSeconds > 0 }),
              Set(data.tasks.map(\.id)).count == data.tasks.count else {
            throw FocusError.invalidTask
        }
        if let world=data.achievementAtlas {
            let ids=Set(world.domains.map(\.id))
            guard !world.domains.isEmpty,ids.count==world.domains.count,ids.contains(world.activeDomainID),
                  world.domains.allSatisfy({$0.radiusX>0 && $0.radiusY>0 && $0.landPolygons.allSatisfy{$0.count>=3 && $0.allSatisfy{$0.x.isFinite && $0.y.isFinite}}}),
                  world.checkpoints.allSatisfy({ids.contains($0.domainID) && !$0.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && $0.position.x.isFinite && $0.position.y.isFinite}),
                  world.cityPieces.allSatisfy({ids.contains($0.domainID) && (1...3).contains($0.floors) && (0...3).contains($0.rotation) && abs(Double($0.column))<100000 && abs(Double($0.row))<100000}),
                  world.achievements.allSatisfy({ids.contains($0.domainID) && $0.position.x.isFinite && $0.position.y.isFinite}),
                  world.milestones.allSatisfy({ids.contains($0.domainID) && $0.targetSteps>0 && $0.completedSteps>=0 && $0.completedSteps<=$0.targetSteps}) else {throw FocusError.invalidTask}
        }
        return data
    }

    func save(_ data: StoredData) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let encoded = try encoder.encode(data)
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try encoded.write(to: fileURL, options: .atomic)
    }
}
