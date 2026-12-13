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
                    get: { draft.status ?? .scheduled },
                    set: { draft.status = $0 })) {
                    ForEach(JobStatus.allCases, id: \.self) { Text($0.rawValue) }
                }
            }
            Section {
                NavigationLink("Time log") { TimeLogView(jobID: draft.id) }
            }
            Section("Contact") {
                TextField("Address", text: text(\.address))
                TextField("Phone", text: text(\.phone)).keyboardType(.phonePad)
                if let url = mapURL { Link("Get directions", destination: url) }
                if let url = phoneURL { Link("Call client", destination: url) }
            }
            Section("Notes") {
                TextField("Notes", text: text(\.notes), axis: .vertical)
                    .lineLimit(4...)
            }
        }
        .navigationTitle("Job details")
        .toolbar {
            Button("Save") {
                let cleaned = rate.replacingOccurrences(of: ",", with: ".")
                draft.rate = Double(cleaned) ?? draft.rate
                store.update(draft)
                dismiss()
            }
            .disabled(draft.title.isEmpty)
        }
    }

    private func text(_ key: WritableKeyPath<Job, String?>) -> Binding<String> {
        Binding(get: { draft[keyPath: key] ?? "" },
                set: { draft[keyPath: key] = $0 })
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