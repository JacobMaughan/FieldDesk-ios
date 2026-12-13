import SwiftUI

struct JobDetailView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Job
    @State private var rate: String

    init(job: Job) {
        _draft = State(initialValue: job)
        _rate = State(initialValue: String(job.rate))
    }

    var body: some View {
        Form {
            Section("Job") {
                TextField("Job title", text: $draft.title)
                TextField("Client", text: $draft.client)
                LabeledContent("Hourly rate") {
                    TextField("Rate", text: $rate).keyboardType(.decimalPad)
                }
                Picker("Status", selection: Binding(
                    get: { draft.status ?? .scheduled }, set: { draft.status = $0 })) {
                    ForEach(JobStatus.allCases, id: \.self) { Text($0.rawValue) }
                }
                NavigationLink("Time log") { TimeLogView(jobID: draft.id) }
            }
            scheduleSection
            Section("Contact") {
                TextField("Address", text: text(\.address))
                TextField("Phone", text: text(\.phone)).keyboardType(.phonePad)
                if let url = mapURL { Link("Get directions", destination: url) }
                if let url = phoneURL { Link("Call client", destination: url) }
            }
            Section("Notes") {
                TextField("Notes", text: text(\.notes), axis: .vertical).lineLimit(4...)
            }
        }
        .navigationTitle("Job details")
        .toolbar {
            Button("Save") {
                draft.rate = number(rate) ?? draft.rate
                store.update(draft)
                dismiss()
            }
            .disabled(draft.title.isEmpty)
        }
    }

    private var scheduleSection: some View {
        Section("Client and schedule") {
            Picker("Saved client", selection: Binding(
                get: { draft.clientID },
                set: { id in
                    draft.clientID = id
                    if let c = store.clients.first(where: { $0.id == id }) {
                        draft.client = c.name
                        draft.phone = c.phone
                        draft.address = c.address
                    }
                })) {
                Text("None").tag(UUID?.none)
                ForEach(store.activeClients) { Text($0.name).tag(Optional($0.id)) }
            }
            Toggle("Scheduled", isOn: Binding(
                get: { draft.date != nil }, set: { draft.date = $0 ? Date() : nil }))
            if draft.date != nil {
                DatePicker("When", selection: Binding(
                    get: { draft.date ?? Date() }, set: { draft.date = $0 }))
            }
            TextField("Assigned to", text: text(\.assigned))
            Button("Assign to me") { draft.assigned = myName }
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
