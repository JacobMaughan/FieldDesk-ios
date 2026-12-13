import SwiftUI
import Security
import AMSMB2

enum Keychain {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrAccount as String: "smbPassword"
    ]
    static func save(_ value: String) {
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = Data(value.utf8)
        SecItemAdd(item as CFDictionary, nil)
    }
    static func load() -> String {
        var q = query
        q[kSecReturnData as String] = true
        var out: AnyObject?
        SecItemCopyMatching(q as CFDictionary, &out)
        return (out as? Data).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }
}

@MainActor
@Observable
final class Syncer {
    var status = ""
    var failed = false
    var lastSynced = UserDefaults.standard.object(forKey: "lastSynced") as? Date
    private var busy = false
    private var again = false
    private var synced = Data()
    private var pending: Task<Void, Never>?

    func fingerprint(_ store: Store) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let jobs = (try? encoder.encode(store.jobs)) ?? Data()
        let clients = (try? encoder.encode(store.clients)) ?? Data()
        let profile = (try? encoder.encode(store.profile)) ?? Data()
        return jobs + clients + profile
    }

    func schedule(_ store: Store) {
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled && fingerprint(store) != synced {
                Task { await sync(store) }
            }
        }
    }

    func sync(_ store: Store) async {
        let defaults = UserDefaults.standard
        let server = defaults.string(forKey: "server") ?? ""
        let share = defaults.string(forKey: "share") ?? ""
        let user = defaults.string(forKey: "user") ?? ""
        if server.isEmpty || share.isEmpty { return }
        if busy { again = true; return }
        busy = true
        status = "Syncing…"
        do {
            let credential = URLCredential(user: user, password: Keychain.load(),
                                           persistence: .forSession)
            guard let url = URL(string: "smb://\(server)"),
                  let client = SMB2Manager(url: url, credential: credential) else {
                throw URLError(.badURL)
            }
            try await client.connectShare(name: share)
            let folder = "FieldDesk"
            try? await client.createDirectory(atPath: folder)
            let files = try await client.contentsOfDirectory(atPath: folder)
            let decoder = JSONDecoder()
            var names = Set<String>()
            for file in files {
                guard let name = file[.nameKey] as? String,
                      let data = try? await client.contents(
                        atPath: "\(folder)/\(name)", progress: nil) else { continue }
                if name.hasSuffix(".name"), let person = try? decoder.decode([String].self, from: data) {
                    names.formUnion(person)
                } else if name.hasSuffix(".json"), let jobs = try? decoder.decode([Job].self, from: data) {
                    store.merge(jobs)
                } else if name.hasSuffix(".clients"),
                          let clients = try? decoder.decode([Client].self, from: data) {
                    store.merge(clients)
                } else if name.hasSuffix(".profile"),
                          let other = try? decoder.decode(BusinessProfile.self, from: data),
                          (other.updated ?? .distantPast) > (store.profile.updated ?? .distantPast) {
                    store.profile = other
                }
            }
            if !myName.isEmpty { names.insert(myName) }
            store.team = names.sorted()
            let sending = fingerprint(store)
            func put<T: Encodable>(_ value: T, _ ext: String) async throws {
                let path = "\(folder)/\(deviceID).\(ext)"
                try? await client.removeFile(atPath: path)
                try await client.write(data: try JSONEncoder().encode(value),
                                       toPath: path, progress: nil)
            }
            try await put(store.jobs, "json")
            try await put([myName].filter { !$0.isEmpty }, "name")
            try await put(store.clients, "clients")
            if store.profile.updated != nil { try await put(store.profile, "profile") }
            synced = sending
            lastSynced = Date()
            defaults.set(lastSynced, forKey: "lastSynced")
            failed = false
            status = "Synced."
        } catch {
            failed = true
            status = "Sync failed: \(error.localizedDescription)"
        }
        busy = false
        if again {
            again = false
            schedule(store)
        }
    }
}

struct SyncView: View {
    @Environment(Store.self) private var store
    @Environment(Syncer.self) private var syncer
    @AppStorage("server") private var server = ""
    @AppStorage("share") private var share = ""
    @AppStorage("user") private var user = ""
    @AppStorage("workerName") private var workerName = ""
    @State private var password = Keychain.load()

    var body: some View {
        NavigationStack {
            Form {
                TextField("Your name", text: $workerName)
                    .textInputAutocapitalization(.words)
                TextField("Server IP, e.g. 192.168.1.10", text: $server)
                TextField("Share name", text: $share)
                TextField("Username", text: $user)
                SecureField("Password", text: $password)
                    .onChange(of: password) { Keychain.save(password) }
                Button("Sync now") { Task { await syncer.sync(store) } }
                    .disabled(server.isEmpty || share.isEmpty)
                if let date = syncer.lastSynced {
                    LabeledContent("Last synced",
                        value: date.formatted(date: .abbreviated, time: .shortened))
                }
                Text(syncer.status)
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .keyboardDone()
            .navigationTitle("Sync")
        }
    }
}
