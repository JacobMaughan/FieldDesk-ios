import Foundation
import Observation

@Observable
final class Store {
    var jobs: [Job] = [] { didSet { try? JSONEncoder().encode(jobs).write(to: url, options: .atomic) } }
    var clients: [Client] = [] { didSet { keep(clients, "clients") } }
    var profile = BusinessProfile() { didSet { keep(profile, "profile") } }
    var team: [String] = [] { didSet { keep(team, "team") } }
    var visible: [Job] { jobs.filter { $0.deleted != true } }
    var activeClients: [Client] {
        clients.filter { $0.deleted != true }.sorted { $0.name < $1.name }
    }
    private let url = URL.documentsDirectory.appending(path: "jobs.json")

    init() {
        if let data = try? Data(contentsOf: url),
           let saved = try? JSONDecoder().decode([Job].self, from: data) { jobs = saved }
        clients = stored("clients") ?? []
        team = stored("team") ?? []
        profile = stored("profile") ?? BusinessProfile()
    }

    private func keep<T: Encodable>(_ value: T, _ key: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(value), forKey: key)
    }
    private func stored<T: Decodable>(_ key: String) -> T? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    func delete(_ ids: [Job.ID]) {
        for i in jobs.indices where ids.contains(jobs[i].id) { jobs[i].deleted = true }
    }

    func update(_ edited: Job) {
        guard let i = jobs.firstIndex(where: { $0.id == edited.id }) else { return }
        var job = edited
        job.entries = jobs[i].entries
        job.deleted = jobs[i].deleted
        // Charges and billing are saved through change(_:_:)
        job.materials = jobs[i].materials
        job.estimateHours = jobs[i].estimateHours
        job.paid = jobs[i].paid
        job.sent = jobs[i].sent
        job.sentTotal = jobs[i].sentTotal
        job.updated = Date()
        jobs[i] = job
    }

    func change(_ id: Job.ID, _ edit: (inout Job) -> Void) {
        guard let i = jobs.firstIndex(where: { $0.id == id }) else { return }
        var job = jobs[i]
        edit(&job)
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
            saveEntry(TimeEntry(worker: deviceID, name: myName), job: id)
        }
    }

    func saveClient(_ client: Client) {
        var new = client
        new.updated = Date()
        if let i = clients.firstIndex(where: { $0.id == new.id }) { clients[i] = new }
        else { clients.append(new) }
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
                if (entry.updated ?? .distantPast) > (old.updated ?? .distantPast) {
                    merged.entries[k] = entry
                }
            }
            result[i] = merged
        }
        jobs = result
    }

    func merge(_ others: [Client]) {
        for other in others {
            if let i = clients.firstIndex(where: { $0.id == other.id }) {
                if other.updated > clients[i].updated { clients[i] = other }
            } else {
                clients.append(other)
            }
        }
    }
}
