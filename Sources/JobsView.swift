import SwiftUI

struct JobsView: View {
    @Environment(Store.self) private var store
    @State private var adding = false
    @State private var mineOnly = false
    @State private var title = ""
    @State private var clientID: UUID?
    @State private var showDone = false
    @State private var rate = "75"
    private let groups = ["Overdue", "Today", "Upcoming", "Unscheduled"]

    private func group(_ job: Job) -> String {
        if job.status == .done { return "Done" }
        guard let date = job.date else { return "Unscheduled" }
        if Calendar.current.isDateInToday(date) { return "Today" }
        return date < Date() ? "Overdue" : "Upcoming"
    }

    private func jobs(in name: String) -> [Job] {
        store.visible
            .filter { group($0) == name && (!mineOnly || $0.isMineOrOpen) }
            .sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }
    }

    var body: some View {
        NavigationStack {
            List {
                Picker("Show", selection: $showDone) {
                    Text("Active").tag(false)
                    Text("Completed").tag(true)
                }
                .pickerStyle(.segmented)
                Toggle("My jobs only", isOn: $mineOnly)
                ForEach(showDone ? ["Done"] : groups, id: \.self) { name in
                    let list = jobs(in: name)
                    if !list.isEmpty {
                        Section(name == "Done" ? "Completed" : name) {
                            ForEach(list) { row($0) }
                                .onDelete { store.delete($0.map { list[$0].id }) }
                        }
                    }
                }
            }
            .navigationTitle("Jobs")
            .toolbar { Button("Add job") { adding = true } }
            .sheet(isPresented: $adding) { addSheet }
        }
    }

    private func row(_ job: Job) -> some View {
        NavigationLink {
            JobDetailView(job: job)
        } label: {
            HStack {
                VStack(alignment: .leading) {
                    Text(job.title).font(.headline)
                    Text(job.client).foregroundStyle(.secondary)
                    if let date = job.date {
                        Text(date.formatted(date: .abbreviated, time: .shortened)).font(.caption)
                    }
                    Text("\(job.hours, specifier: "%.2f") hours").font(.caption)
                    if !job.working.isEmpty {
                        Text("Working: " + job.working.joined(separator: ", ")).font(.caption)
                    }
                }
                Spacer()
                Button(job.isRunning ? "Clock out" : "Clock in") { store.toggleClock(job.id) }
                    .buttonStyle(.borderedProminent)
                    .tint(job.isRunning ? .red : .green)
            }
        }
    }

    private func addJob() {
        let saved = store.clients.first { $0.id == clientID }
        var job = Job(title: title, client: saved?.name ?? "", rate: number(rate) ?? 0)
        job.clientID = saved?.id
        job.phone = saved?.phone
        job.address = saved?.address
        store.jobs.append(job)
        title = ""; clientID = nil; adding = false
    }

    private var addSheet: some View {
        NavigationStack {
            Form {
                TextField("Job title", text: $title)
                Picker("Client", selection: $clientID) {
                    Text("None").tag(UUID?.none)
                    ForEach(store.activeClients) { Text($0.name).tag(Optional($0.id)) }
                }
                LabeledContent("Hourly rate") {
                    TextField("Rate", text: $rate).keyboardType(.decimalPad)
                }
            }
            .keyboardDone()
            .navigationTitle("New job")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { adding = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        addJob()
                    }
                    .disabled(title.isEmpty)
                }
            }
        }
    }
}
