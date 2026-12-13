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

enum JobStatus: String, Codable, CaseIterable {
    case scheduled = "Scheduled"
    case inProgress = "In progress"
    case done = "Done"
}

struct Job: Identifiable, Codable {
    var id = UUID()
    var title: String
    var client: String
    var rate: Double
    var entries: [TimeEntry] = []
    var deleted: Bool?
    var address: String?
    var phone: String?
    var notes: String?
    var status: JobStatus?
    var updated: Date?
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

    // Saves edited details without touching time entries
    func update(_ edited: Job) {
        guard let i = jobs.firstIndex(where: { $0.id == edited.id }) else { return }
        var job = edited
        job.entries = jobs[i].entries
        job.deleted = jobs[i].deleted
        job.updated = Date()
        jobs[i] = job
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
            guard let i = result.firstIndex(where: { $0.id == other.id }) else {
                result.append(other)
                continue
            }
            let mine = result[i]
            var merged = (other.updated ?? .distantPast) > (mine.updated ?? .distantPast) ? other : mine
            merged.deleted = mine.deleted == true || other.deleted == true
            merged.entries = mine.entries
            for entry in other.entries {
                if let k = merged.entries.firstIndex(where: { $0.id == entry.id }) {
                    if merged.entries[k].end == nil { merged.entries[k] = entry }
                } else {
                    merged.entries.append(entry)
                }
            }
            result[i] = merged
        }
        jobs = result
    }
}