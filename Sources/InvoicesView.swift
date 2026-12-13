import SwiftUI

struct InvoicesView: View {
    @Environment(Store.self) private var store

    private func sent(paid: Bool) -> [Job] {
        store.visible
            .filter { $0.sent != nil && ($0.paid == true) == paid }
            .sorted { ($0.sent ?? .distantPast) > ($1.sent ?? .distantPast) }
    }

    var body: some View {
        NavigationStack {
            List {
                section("Unpaid", sent(paid: false))
                section("Paid", sent(paid: true))
            }
            .navigationTitle("Invoices sent")
        }
    }

    private func section(_ title: String, _ jobs: [Job]) -> some View {
        Section(title) {
            ForEach(jobs) { job in
                NavigationLink {
                    BillingView(jobID: job.id)
                } label: {
                    VStack(alignment: .leading) {
                        Text(job.title).font(.headline)
                        Text("\(job.client), \(money(job.sentTotal ?? 0))")
                        if let date = job.sent {
                            Text("Sent " + date.formatted(date: .abbreviated, time: .omitted))
                                .font(.caption)
                        }
                    }
                }
            }
        }
    }
}

struct BillingView: View {
    @Environment(Store.self) private var store
    let jobID: Job.ID
    @State private var estimate = ""
    @State private var pdf: URL?

    var body: some View {
        if let job = store.jobs.first(where: { $0.id == jobID }) {
            Form {
                estimateSection(job)
                invoiceSection(job)
                if let pdf { ShareLink("Share \(pdf.lastPathComponent)", item: pdf) }
            }
            .keyboardDone()
            .navigationTitle("Billing")
            .onAppear { estimate = job.estimateHours.map { String($0) } ?? "" }
        }
    }

    private func estimateSection(_ job: Job) -> some View {
        Section("Estimate") {
            LabeledContent("Estimated hours") {
                TextField("0", text: $estimate).keyboardType(.decimalPad)
            }
            Button("Create estimate PDF") {
                let hours = number(estimate) ?? 0
                store.change(jobID) { $0.estimateHours = hours }
                pdf = makePDF(job, store.profile, estimateHours: hours)
            }
        }
    }

    private func invoiceSection(_ job: Job) -> some View {
        Section("Invoice") {
            LabeledContent("Current total", value: money(job.total(store.profile)))
            Button("Create invoice PDF") { pdf = makePDF(job, store.profile) }
            Button(job.sent == nil ? "Mark as sent" : "Mark as sent again") {
                let total = job.total(store.profile)
                store.change(jobID) { $0.sent = Date(); $0.sentTotal = total }
            }
            if job.sent != nil {
                Toggle("Paid", isOn: Binding(
                    get: { job.paid == true },
                    set: { value in store.change(jobID) { $0.paid = value } }))
            }
        }
    }
}
