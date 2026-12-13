import SwiftUI

@main
struct FieldDeskApp: App {
    @State private var store = Store()
    var body: some Scene {
        WindowGroup {
            TabView {
                JobsView().tabItem { Label("Jobs", systemImage: "wrench.and.screwdriver") }
                InvoicesView().tabItem { Label("Invoices", systemImage: "doc.text") }
                SyncView().tabItem { Label("Sync", systemImage: "arrow.triangle.2.circlepath") }
                BusinessView().tabItem { Label("Business", systemImage: "building.2") }
            }
            .environment(store)
        }
    }
}
