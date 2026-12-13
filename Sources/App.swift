import SwiftUI
import UserNotifications

@main
struct FieldDeskApp: App {
    @State private var store = Store()
    @State private var syncer = Syncer()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            TabView {
                JobsView().tabItem { Label("Jobs", systemImage: "wrench.and.screwdriver") }
                ClientsView().tabItem { Label("Clients", systemImage: "person.2") }
                InvoicesView().tabItem { Label("Invoices", systemImage: "doc.text") }
                SyncView()
                    .tabItem { Label("Sync", systemImage: "arrow.triangle.2.circlepath") }
                    .badge(syncer.failed ? Text("!") : nil)
                BusinessView().tabItem { Label("Business", systemImage: "building.2") }
            }
            .environment(store)
            .environment(syncer)
            .task(id: phase) {
                while phase == .active && !Task.isCancelled {
                    await syncer.sync(store)
                    try? await Task.sleep(for: .seconds(60))
                }
            }
            .onChange(of: syncer.fingerprint(store), initial: true) {
                syncer.schedule(store)
                updateReminders(store.visible)
            }
        }
    }
}

func updateReminders(_ jobs: [Job]) {
    let center = UNUserNotificationCenter.current()
    center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
        guard granted else { return }
        center.removeAllPendingNotificationRequests()
        let upcoming = jobs
            .filter { $0.isMineOrOpen && $0.status != .done }
            .compactMap { job in job.date.map { (job, $0.addingTimeInterval(-3600)) } }
            .filter { $0.1 > Date() }
            .sorted { $0.1 < $1.1 }
            .prefix(60)
        for (job, time) in upcoming {
            let content = UNMutableNotificationContent()
            content.title = "Job in 1 hour"
            content.body = "\(job.title), \(job.client)"
            content.sound = .default
            let parts = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute], from: time)
            center.add(UNNotificationRequest(
                identifier: job.id.uuidString, content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
    }
}
