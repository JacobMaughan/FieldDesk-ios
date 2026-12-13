import SwiftUI
import ContactsUI

final class ContactPicker: NSObject, CNContactPickerDelegate {
    static let shared = ContactPicker()
    private var done: ((Client) -> Void)?

    func pick(_ done: @escaping (Client) -> Void) {
        self.done = done
        let picker = CNContactPickerViewController()
        picker.delegate = self
        let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        var top = scene?.windows.first(where: \.isKeyWindow)?.rootViewController
        while let next = top?.presentedViewController { top = next }
        top?.present(picker, animated: true)
    }

    func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
        var client = Client()
        client.name = CNContactFormatter.string(from: contact, style: .fullName)
            ?? contact.organizationName
        client.phone = contact.phoneNumbers.first?.value.stringValue ?? ""
        client.email = contact.emailAddresses.first.map { $0.value as String } ?? ""
        if let address = contact.postalAddresses.first?.value {
            client.address = CNPostalAddressFormatter.string(from: address, style: .mailingAddress)
        }
        done?(client)
    }
}

struct ClientsView: View {
    @Environment(Store.self) private var store
    @State private var editing: Client?

    var body: some View {
        NavigationStack {
            List(store.activeClients) { client in
                Button(client.name) { editing = client }
                    .swipeActions {
                        Button("Delete", role: .destructive) {
                            var removed = client
                            removed.deleted = true
                            store.saveClient(removed)
                        }
                    }
            }
            .navigationTitle("Clients")
            .toolbar { Button("Add") { editing = Client() } }
            .sheet(item: $editing) { ClientEditor(client: $0) }
        }
    }
}

struct ClientEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var client: Client

    var body: some View {
        NavigationStack {
            Form {
                Button("Fill from Contacts") {
                    ContactPicker.shared.pick { picked in
                        client.name = picked.name
                        client.phone = picked.phone
                        client.email = picked.email
                        client.address = picked.address
                    }
                }
                TextField("Name", text: $client.name)
                TextField("Phone", text: $client.phone).keyboardType(.phonePad)
                TextField("Email", text: $client.email).keyboardType(.emailAddress)
                TextField("Address", text: $client.address, axis: .vertical)
            }
            .keyboardDone()
            .navigationTitle("Client")
            .toolbar {
                Button("Save") { store.saveClient(client); dismiss() }
                    .disabled(client.name.isEmpty)
            }
        }
    }
}
