import SwiftUI

struct JobDetailView: View {
    @Environment(Store.self) private var store
    @State private var draft: Job
    @State private var rate: String

    init(job: Job) {
        _draft = State(initialValue: job)
        _rate = State(initialValue: String(job.rate))
    }

    var body: some View {
        Form {
            jobSection
            ChargesSection(jobID: draft.id)
            Section {
                NavigationLink("Time log") { TimeLogView(jobID: draft.id) }
                NavigationLink("Billing") { BillingView(jobID: draft.id) }
            }
            contactSection
            Section("Notes") {
                TextField("Notes", text: text(\.notes), axis: .vertical).lineLimit(4...)
            }
        }
        .keyboardDone()
        .navigationTitle("Job details")
        .onChange(of: draft) { store.update(draft) }
        .onChange(of: rate) { draft.rate = number(rate) ?? draft.rate }
    }

    private var jobSection: some View {
        Section("Job") {
            TextField("Job title", text: $draft.title)
            clientPicker
            LabeledContent("Hourly rate") {
                TextField("Rate", text: $rate).keyboardType(.decimalPad)
            }
            Picker("Status", selection: Binding(
                get: { draft.status ?? .scheduled }, set: { draft.status = $0 })) {
                ForEach(JobStatus.allCases, id: \.self) { Text($0.rawValue) }
            }
            Picker("Assigned to", selection: text(\.assigned)) {
                Text("Anyone").tag("")
                ForEach(names, id: \.self) { Text($0).tag($0) }
            }
            Toggle("Scheduled", isOn: Binding(
                get: { draft.date != nil }, set: { draft.date = $0 ? Date() : nil }))
            if draft.date != nil {
                DatePicker("When", selection: Binding(
                    get: { draft.date ?? Date() }, set: { draft.date = $0 }))
            }
        }
    }

    private var names: [String] {
        let all = store.team + [myName, draft.assigned ?? ""]
        return Set(all.filter { !$0.isEmpty }).sorted()
    }

    private var clientPicker: some View {
        Picker("Client", selection: Binding(
            get: { draft.clientID },
            set: { id in
                draft.clientID = id
                if let c = store.clients.first(where: { $0.id == id }) {
                    draft.client = c.name
                    draft.phone = c.phone
                    draft.address = c.address
                }
            })) {
            Text(draft.clientID == nil && !draft.client.isEmpty ? draft.client : "None")
                .tag(UUID?.none)
            ForEach(store.activeClients) { Text($0.name).tag(Optional($0.id)) }
        }
    }

    private var contactSection: some View {
        Section("Contact") {
            TextField("Address", text: text(\.address))
            TextField("Phone", text: text(\.phone)).keyboardType(.phonePad)
            if let url = mapURL { Link("Get directions", destination: url) }
            if let url = phoneURL { Link("Call client", destination: url) }
        }
    }

    private func text(_ key: WritableKeyPath<Job, String?>) -> Binding<String> {
        Binding(get: { draft[keyPath: key] ?? "" }, set: { draft[keyPath: key] = $0 })
    }

    private var mapURL: URL? {
        guard let address = draft.address, !address.isEmpty else { return nil }
        var parts = URLComponents(string: "https://maps.apple.com/")
        parts?.queryItems = [URLQueryItem(name: "q", value: address)]
        return parts?.url
    }

    private var phoneURL: URL? {
        let digits = (draft.phone ?? "").filter { $0.isNumber || $0 == "+" }
        return digits.isEmpty ? nil : URL(string: "tel:\(digits)")
    }
}

struct ChargesSection: View {
    @Environment(Store.self) private var store
    let jobID: Job.ID
    @State private var name = ""
    @State private var quantity = "1"
    @State private var price = ""

    private var items: [Material] {
        store.jobs.first { $0.id == jobID }?.materials ?? []
    }

    var body: some View {
        Section("Charges and materials") {
            ForEach(items) { item in
                LabeledContent("\(item.name) x \(item.quantity.formatted())",
                               value: money(item.total))
            }
            .onDelete { offsets in
                store.change(jobID) { $0.materials?.remove(atOffsets: offsets) }
            }
            TextField("Item", text: $name)
            LabeledContent("Quantity") {
                TextField("1", text: $quantity).keyboardType(.decimalPad)
            }
            LabeledContent("Price each") {
                TextField("0.00", text: $price).keyboardType(.decimalPad)
            }
            Button("Add charge", action: add)
                .disabled(name.isEmpty || number(price) == nil)
        }
    }

    private func add() {
        guard let q = number(quantity), let p = number(price) else { return }
        let item = Material(name: name, quantity: q, price: p)
        store.change(jobID) { $0.materials = ($0.materials ?? []) + [item] }
        name = ""; quantity = "1"; price = ""
    }
}
