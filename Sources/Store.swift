import Foundation
import Observation

let deviceID: String = {
    if let id = UserDefaults.standard.string(forKey: "deviceID") { return id }
    let id = UUID().uuidString
    UserDefaults.standard.set(id, forKey: "deviceID")
    return id
}()

struct TimeEntry: Identifiable, Codable {
    var id = UUID()
    var start = Date()
    var end: Date?
    var worker: String?
    var isMine: Bool { worker == nil || worker == deviceID }
    var hours: Double { (end ?? Date()).timeIntervalSince(start) / 3600 }
}

struct Job: Identifiable, Codable {
    var id = UUID()
    var title: String
    var client: String
    var rate: Double
    var entries: [TimeEntry] = []
    var deleted: Bool?
    var isRunning: Bool { entries.contains { $0.end == nil && $0.isMine } }
    var hours: Double { entries.reduce(0) { $0 + $1.hours } }
    var total: Double { hours * rate }
}

@Observable
final class Store {
    var jobs: [Job] = [] { didSet { save() } }
    var visible: [Job] { jobs.filter { $0.deleted != true } }
    private let url = URL.documentsDirectory.appending(path: "jobs.json")

    init() {
        if let data = try? Data(contentsOf: url),
           let saved = try? JSONDecoder().decode([Job].self, from: data) {
            jobs = saved
        }
    }

    private func save() {
        try? JSONEncoder().encode(jobs).write(to: url, options: .atomic)
    }

    func delete(_ offsets: IndexSet) {
        let ids = offsets.map { visible[$0].id }
        for i in jobs.indices where ids.contains(jobs[i].id) {
            jobs[i].deleted = true
        }
    }

    func toggleClock(_ id: Job.ID) {
        guard let i = jobs.firstIndex(where: { $0.id == id }) else { return }
        if let e = jobs[i].entries.firstIndex(where: { $0.end == nil && $0.isMine }) {
            jobs[i].entries[e].end = Date()
        } else {
            jobs[i].entries.append(TimeEntry(worker: deviceID))
        }
    }

    func merge(_ others: [Job]) {
        var result = jobs
        for other in others {
            guard let i = result.firstIndex(where: {$0.id == other.id }) else {
                result.append(other)
                continue
            }
            if other.deleted == true { result[i].deleted = true }
            for entry in other.entries {
                if let k = result[i].entries.firstIndex(where: { $0.id == entry.id }) {
                    if result[i].entries[k].end == nil { result[i].entries[k] = entry }
                } else {
                    result[i].entries.append(entry)
                }
            }
        }
        jobs = result
    }
}
