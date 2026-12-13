import SwiftUI

struct InvoicesView: View {
    @Environment(Store.self) private var store

    var body: some View {
        NavigationStack {
            List(store.visible) { job in
                NavigationLink {
                    InvoiceView(jobID: job.id)
                } label: {
                    LabeledContent(job.title, value: job.paid == true ? "Paid" : "Unpaid")
                }
            }
            .navigationTitle("Billing")
        }
    }
}

struct InvoiceView: View {
    @Environment(Store.self) private var store
    let jobID: Job.ID
    @State private var name = ""
    @State private var quantity = "1"
    @State private var price = ""
    @State private var estimate = ""
    @State private var pdf: URL?

    var body: some View {
        if let job = store.jobs.first(where: { $0.id == jobID }) {
            Form {
                Section("Materials and charges") {
                    ForEach(job.materials ?? []) { item in
                        LabeledContent("\(item.name) x \(item.quantity.formatted())",
                                       value: money(item.total))
                    }
                    .onDelete { offsets in
                        change(job) { $0.materials?.remove(atOffsets: offsets) }
                    }
                    TextField("Item", text: $name)
                    LabeledContent("Quantity") {
                        TextField("1", text: $quantity).keyboardType(.decimalPad)
                    }
                    LabeledContent("Price each") {
                        TextField("0.00", text: $price).keyboardType(.decimalPad)
                    }
                    Button("Add item") {
                        guard let q = number(quantity), let p = number(price) else { return }
                        change(job) {
                            $0.materials = ($0.materials ?? [])
                                + [Material(name: name, quantity: q, price: p)]
                        }
                        name = ""; quantity = "1"; price = ""
                    }
                    .disabled(name.isEmpty || number(price) == nil)
                }
                Section("Estimate") {
                    LabeledContent("Estimated hours") {
                        TextField("0", text: $estimate).keyboardType(.decimalPad)
                    }
                    Button("Create estimate PDF") {
                        let hours = number(estimate) ?? 0
                        change(job) { $0.estimateHours = hours }
                        pdf = makePDF(job, store.profile, estimateHours: hours)
                    }
                }
                Section("Invoice") {
                    Toggle("Paid", isOn: Binding(
                        get: { job.paid == true },
                        set: { value in change(job) { $0.paid = value } }))
                    Button("Create invoice PDF") { pdf = makePDF(job, store.profile) }
                }
                if let pdf { ShareLink("Share \(pdf.lastPathComponent)", item: pdf) }
            }
            .navigationTitle(job.title)
            .onAppear { estimate = job.estimateHours.map { String($0) } ?? "" }
        }
    }

    private func change(_ job: Job, _ edit: (inout Job) -> Void) {
        var copy = job
        edit(&copy)
        store.update(copy)
        pdf = nil
    }
}
