import SwiftUI

struct TimeLogView: View {
    @Environment(Store.self) private var store
    let jobID: Job.ID
    @State private var editing: TimeEntry?

    private var entries: [TimeEntry] {
        let job = store.jobs.first { $0.id == jobID }
        return (job?.log ?? []).sorted { $0.start > $1.start }
    }

    var body: some View {
        List {
            ForEach(entries) { entry in
                Button { editing = entry } label: {
                    VStack(alignment: .leading) {
                        Text(entry.displayName).font(.headline)
                        Text(entry.start.formatted(date: .abbreviated, time: .shortened))
                        Text(entry.end == nil ? "Still working"
                             : String(format: "%.2f hours", entry.hours))
                            .font(.caption)
                    }
                }
                .swipeActions {
                    Button("Delete", role: .destructive) {
                        var removed = entry
                        removed.deleted = true
                        store.saveEntry(removed, job: jobID)
                    }
                }
            }
        }
        .navigationTitle("Time log")
        .toolbar {
            Button("Add entry") {
                editing = TimeEntry(end: Date(), worker: deviceID,
                    name: UserDefaults.standard.string(forKey: "workerName"))
            }
        }
        .sheet(item: $editing) { entry in
            EntryEditor(entry: entry) { store.saveEntry($0, job: jobID) }
        }
    }
}

struct EntryEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var entry: TimeEntry
    let onSave: (TimeEntry) -> Void

    var body: some View {
        NavigationStack {
            Form {
                TextField("Employee", text: Binding(
                    get: { entry.name ?? "" }, set: { entry.name = $0 }))
                DatePicker("Start", selection: $entry.start)
                Toggle("Still working", isOn: Binding(
                    get: { entry.end == nil },
                    set: { entry.end = $0 ? nil : Date() }))
                if entry.end != nil {
                    DatePicker("End", selection: Binding(
                        get: { entry.end ?? Date() }, set: { entry.end = $0 }))
                }
            }
            .navigationTitle("Time entry")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(entry); dismiss() }
                        .disabled(entry.end.map { $0 < entry.start } ?? false)
                }
            }
        }
    }
}