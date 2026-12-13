import Foundation

let deviceID: String = {
    if let id = UserDefaults.standard.string(forKey: "deviceID") { return id }
    let id = UUID().uuidString
    UserDefaults.standard.set(id, forKey: "deviceID")
    return id
}()

var myName: String { UserDefaults.standard.string(forKey: "workerName") ?? "" }

struct TimeEntry: Identifiable, Codable, Equatable {
    var id = UUID()
    var start = Date()
    var end: Date?
    var worker: String?
    var name: String?
    var deleted: Bool?
    var updated: Date?
    var isMine: Bool { worker == nil || worker == deviceID }
    var hours: Double { max(0, (end ?? Date()).timeIntervalSince(start)) / 3600 }
    var displayName: String { (name ?? "").isEmpty ? "Unnamed" : name! }
}

enum JobStatus: String, Codable, CaseIterable {
    case scheduled = "Scheduled"
    case inProgress = "In progress"
    case done = "Done"
}

struct Material: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var quantity: Double
    var price: Double
    var total: Double { quantity * price }
}

struct Job: Identifiable, Codable, Equatable {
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
    var clientID: UUID?
    var date: Date?
    var assigned: String?
    var estimateHours: Double?
    var sent: Date?
    var sentTotal: Double?
    var log: [TimeEntry] { entries.filter { $0.deleted != true } }
    var isRunning: Bool { log.contains { $0.end == nil && $0.isMine } }
    var working: [String] { log.filter { $0.end == nil }.map(\.displayName) }
    var hours: Double { log.reduce(0) { $0 + $1.hours } }
    var isMineOrOpen: Bool {
        let who = assigned ?? ""
        return who.isEmpty || who.caseInsensitiveCompare(myName) == .orderedSame
    }
}

struct Client: Identifiable, Codable {
    var id = UUID()
    var name = ""
    var phone = ""
    var email = ""
    var address = ""
    var deleted: Bool?
    var updated = Date()
}

struct BusinessProfile: Codable {
    var name = ""
    var phone = ""
    var email = ""
    var address = ""
    var logo: Data?
    var taxRate = 0.0
    var taxLabor = false
    var taxMaterials = false
    var updated: Date?
}

extension Job {
    func total(_ business: BusinessProfile) -> Double {
        let labor = (hours * 100).rounded() / 100 * rate
        let parts = (materials ?? []).reduce(0) { $0 + $1.total }
        let taxable = (business.taxLabor ? labor : 0) + (business.taxMaterials ? parts : 0)
        return labor + parts + (taxable * business.taxRate).rounded() / 100
    }
}

func number(_ text: String) -> Double? {
    Double(text.replacingOccurrences(of: ",", with: "."))
}

func money(_ value: Double) -> String {
    value.formatted(.currency(code: "USD"))
}
