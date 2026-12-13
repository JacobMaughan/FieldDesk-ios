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

struct SyncView: View {
    @Environment(Store.self) private var store
    @AppStorage("server") private var server = ""
    @AppStorage("share") private var share = ""
    @AppStorage("user") private var user = ""
    @AppStorage("workerName") private var workerName = ""
    @State private var password = Keychain.load()
    @State private var status = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("Your name", text: $workerName)
                    .textInputAutocapitalization(.words)
                TextField("Server IP, e.g. 192.168.1.10", text: $server)
                TextField("Share name", text: $share)
                TextField("Username", text: $user)
                SecureField("Password", text: $password)
                Button("Sync now") { Task { await sync() } }
                    .disabled(busy || server.isEmpty || share.isEmpty)
                Text(status)
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .navigationTitle("Sync")
        }
    }

    @MainActor
    private func sync() async {
        busy = true
        defer { busy = false }
        status = "Syncing…"
        Keychain.save(password)
        do {
            let credential = URLCredential(user: user, password: password,
                                           persistence: .forSession)
            guard let url = URL(string: "smb://\(server)"),
                  let client = SMB2Manager(url: url, credential: credential) else {
                status = "Check the server address."
                return
            }
            try await client.connectShare(name: share)
            let folder = "FieldDesk"
            try? await client.createDirectory(atPath: folder)
            let files = try await client.contentsOfDirectory(atPath: folder)
            for file in files {
                guard let name = file[.nameKey] as? String,
                    name.hasSuffix(".json") || name.hasSuffix(".profile") else { continue }
                let data = try await client.contents(atPath: "\(folder)/\(name)", progress: nil)
                if name.hasSuffix(".json") {
                    store.merge(try JSONDecoder().decode([Job].self, from: data))
                } else {
                    let other = try JSONDecoder().decode(BusinessProfile.self, from: data)
                    if (other.updated ?? .distantPast) > (store.profile.updated ?? .distantPast) {
                        store.profile = other
                    }
                }
            }
            let mine = "\(folder)/\(deviceID).json"
            try? await client.removeFile(atPath: mine)
            try await client.write(data: try JSONEncoder().encode(store.jobs),
                                toPath: mine, progress: nil)
            if store.profile.updated != nil {
                let path = "\(folder)/\(deviceID).profile"
                try? await client.removeFile(atPath: path)
                try await client.write(data: try JSONEncoder().encode(store.profile),
                                    toPath: path, progress: nil)
            }
            status = "Synced."
        } catch {
            status = "Sync failed: \(error.localizedDescription)"
        }
    }
}