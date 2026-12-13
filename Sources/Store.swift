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
    var name: String?
    var deleted: Bool?
    var updated: Date?
    var isMine: Bool { worker == nil || worker == deviceID }
    var hours: Double { max(0, (end ?? Date()).timeIntervalSince(start)) / 3600 }
    var displayName: String {
        if let name, !name.isEmpty { return name }
        return "Unnamed"
    }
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
    var materials: [Material]?
    var paid: Bool?
    var log: [TimeEntry] { entries.filter { $0.deleted != true } }
    var isRunning: Bool { log.contains { $0.end == nil && $0.isMine } }
    var working: [String] { log.filter { $0.end == nil }.map(\.displayName) }
    var hours: Double { log.reduce(0) { $0 + $1.hours } }
    var total: Double { hours * rate }
}

@Observable
final class Store {
    var jobs: [Job] = [] { didSet { save() } }
    var profile = BusinessProfile.load() { didSet { profile.store() } }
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

    func update(_ edited: Job) {
        guard let i = jobs.firstIndex(where: { $0.id == edited.id }) else { return }
        var job = edited
        job.entries = jobs[i].entries
        job.deleted = jobs[i].deleted
        job.updated = Date()
        jobs[i] = job
    }

    func saveEntry(_ entry: TimeEntry, job id: Job.ID) {
        guard let i = jobs.firstIndex(where: { $0.id == id }) else { return }
        var new = entry
        new.updated = Date()
        if let k = jobs[i].entries.firstIndex(where: { $0.id == new.id }) {
            jobs[i].entries[k] = new
        } else {
            jobs[i].entries.append(new)
        }
    }

    func toggleClock(_ id: Job.ID) {
        guard let job = jobs.first(where: { $0.id == id }) else { return }
        if var open = job.log.first(where: { $0.end == nil && $0.isMine }) {
            open.end = Date()
            saveEntry(open, job: id)
        } else {
            let name = UserDefaults.standard.string(forKey: "workerName")
            saveEntry(TimeEntry(worker: deviceID, name: name), job: id)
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
                guard let k = merged.entries.firstIndex(where: { $0.id == entry.id }) else {
                    merged.entries.append(entry)
                    continue
                }
                let old = merged.entries[k]
                let newer = (entry.updated ?? .distantPast) > (old.updated ?? .distantPast)
                let closesOld = entry.updated == nil && old.updated == nil && old.end == nil
                if newer || closesOld { merged.entries[k] = entry }
            }
            result[i] = merged
        }
        jobs = result
    }
}