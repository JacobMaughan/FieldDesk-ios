import SwiftUI
import PhotosUI

struct Material: Identifiable, Codable {
    var id = UUID()
    var name: String
    var quantity: Double
    var price: Double
    var total: Double { quantity * price }
}

struct BusinessProfile: Codable {
    var name = ""
    var phone = ""
    var email = ""
    var address = ""
    var logo: Data?
    var taxRate = 0.0
    var taxLabor = false
    var taxMaterials = false
    var updated: Date?

    static func load() -> BusinessProfile {
        guard let data = UserDefaults.standard.data(forKey: "profile"),
              let saved = try? JSONDecoder().decode(BusinessProfile.self, from: data)
        else { return BusinessProfile() }
        return saved
    }
    func store() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: "profile")
    }
}

struct BusinessView: View {
    @Environment(Store.self) private var store
    @State private var draft = BusinessProfile()
    @State private var rate = ""
    @State private var photo: PhotosPickerItem?
    @State private var status = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Business") {
                    TextField("Name", text: $draft.name)
                    TextField("Phone", text: $draft.phone).keyboardType(.phonePad)
                    TextField("Email", text: $draft.email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                    TextField("Address", text: $draft.address, axis: .vertical)
                }
                Section("Logo") {
                    if let data = draft.logo, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFit().frame(height: 80)
                    }
                    PhotosPicker("Choose logo", selection: $photo, matching: .images)
                }
                Section("Sales tax") {
                    LabeledContent("Rate %") {
                        TextField("0", text: $rate).keyboardType(.decimalPad)
                    }
                    Toggle("Tax labor", isOn: $draft.taxLabor)
                    Toggle("Tax materials", isOn: $draft.taxMaterials)
                }
                Button("Save") {
                    draft.taxRate = Double(rate.replacingOccurrences(of: ",", with: ".")) ?? 0
                    draft.updated = Date()
                    store.profile = draft
                    status = "Saved."
                }
                Text(status)
            }
            .navigationTitle("Business")
            .onAppear {
                draft = store.profile
                rate = String(draft.taxRate)
                status = ""
            }
            .onChange(of: photo) {
                Task {
                    guard let data = try? await photo?.loadTransferable(type: Data.self),
                          let image = UIImage(data: data) else { return }
                    let size = CGSize(width: 300,
                        height: 300 * image.size.height / image.size.width)
                    draft.logo = image.preparingThumbnail(of: size)?.pngData()
                }
            }
        }
    }
}