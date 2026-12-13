import SwiftUI

struct InvoicesView: View {
    @Environment(Store.self) private var store

    var body: some View {
        NavigationStack {
            List(store.visible) { job in
                ShareLink(item: invoice(job)) {
                    LabeledContent(job.title, value: job.total.formatted(.currency(code: "USD")))
                }
            }
            .navigationTitle("Invoices")
        }
    }

    private func invoice(_ job: Job) -> String {
        """
        Invoice for \(job.client)
        Job: \(job.title)
        Hours: \(String(format: "%.2f", job.hours))
        Rate: \(job.rate.formatted(.currency(code: "USD")))
        Total: \(job.total.formatted(.currency(code: "USD")))
        """
    }
}
