import Foundation
import Observation

struct TimeEntry: Identifiable, Codable {
    var id = UUID()
    var start = Date()
    var end: Date?
    var hours: Double { (end ?? Date()).timeIntervalSince(start) / 3600 }
}

struct Job: Identifiable, Codable {
    var id = UUID()
    var title: String
    var client: String
    var rate: Double
    var entries: [TimeEntry] = []
    var isRunning: Bool { entries.contains { $0.end == nil } }
    var hours: Double { entries.reduce(0) { $0 + $1.hours } }
    var total: Double { hours * rate }
}

@Observable
final class Store {
    var jobs: [Job] = [] { didSet { save() } }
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

    func toggleClock(_ id: Job.ID) {
        guard let i = jobs.firstIndex(where: { $0.id == id }) else { return }
        if let e = jobs[i].entries.firstIndex(where: { $0.end == nil }) {
            jobs[i].entries[e].end = Date()
        } else {
            jobs[i].entries.append(TimeEntry())
        }
    }
}
