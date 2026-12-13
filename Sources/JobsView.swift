import SwiftUI

struct JobsView: View {
    @Environment(Store.self) private var store
    @State private var adding = false
    @State private var title = ""
    @State private var client = ""
    @State private var rate = 75.0

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.visible) { job in
                    NavigationLink {
                        JobDetailView(job: job)
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(job.title).font(.headline)
                                Text(job.client).foregroundStyle(.secondary)
                                Text("\((job.status ?? .scheduled).rawValue), \(job.hours, specifier: "%.2f") hours")
                                    .font(.caption)
                                if !job.working.isEmpty {
                                    Text("Working: " + job.working.joined(separator: ", ")).font(.caption)
                                }
                            }
                            Spacer()
                            Button(job.isRunning ? "Clock out" : "Clock in") {
                                store.toggleClock(job.id)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(job.isRunning ? .red : .green)
                        }
                    }
                }
                .onDelete { store.delete($0) }
            }
            .navigationTitle("Jobs")
            .toolbar { Button("Add job") { adding = true } }
            .sheet(isPresented: $adding) {
                NavigationStack {
                    Form {
                        TextField("Job title", text: $title)
                        TextField("Client", text: $client)
                        LabeledContent("Hourly rate") {
                            TextField("Rate", value: $rate, format: .number)
                                .keyboardType(.decimalPad)
                        }
                    }
                    .navigationTitle("New job")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { adding = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") {
                                store.jobs.append(Job(title: title, client: client, rate: rate))
                                title = ""; client = ""; adding = false
                            }
                            .disabled(title.isEmpty)
                        }
                    }
                }
            }
        }
    }
}
