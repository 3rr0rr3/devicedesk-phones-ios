import SwiftUI

@main
struct PhoneInventoryApp: App {
    var body: some Scene { WindowGroup { OfflineInventory() } }
}

private struct OfflineInventory: View {
    @State private var search = ""
    @State private var order: PhoneOrder = .ext
    private let snapshot: PhoneResponse? = {
        guard let url = Bundle.main.url(forResource: "PhoneSnapshot", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(PhoneResponse.self, from: data)
    }()
    private var phones: [Phone] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return (snapshot?.phones ?? []).filter { phone in
            query.isEmpty || [phone.person, phone.extension, phone.model, phone.serial, phone.instanceId]
                .contains { $0.localizedCaseInsensitiveContains(query) }
        }.sorted { lhs, rhs in
            let result = order.value(lhs).localizedStandardCompare(order.value(rhs))
            return result == .orderedSame ? lhs.id < rhs.id : result == .orderedAscending
        }
    }
    var body: some View {
        NavigationStack {
            List {
                Section { Text("\(phones.count) phones · Offline snapshot").foregroundStyle(.secondary) }
                if snapshot == nil { Text("No local inventory was packaged with this app.") }
                else if phones.isEmpty { Text("No matching phones.") }
                ForEach(phones) { phone in
                    NavigationLink {
                        Form {
                            LabeledContent("Extension", value: phone.extension)
                            LabeledContent("Assigned to", value: phone.person)
                            LabeledContent("Model", value: phone.model)
                            LabeledContent("Serial number", value: phone.serial)
                            LabeledContent("Instance ID", value: phone.instanceId)
                            LabeledContent("Clinic", value: phone.clinic ?? "Unassigned")
                            Section("Password") {
                                Text(phone.password.flatMap { $0.isEmpty ? nil : $0 } ?? "Not recorded")
                                    .font(.body.monospaced()).textSelection(.enabled)
                            }
                        }.navigationTitle("Phone details").privacySensitive()
                    } label: {
                        VStack(alignment: .leading) {
                            Text(phone.person.isEmpty ? phone.extension : phone.person).font(.headline)
                            Text("\(phone.extension) · \(phone.model)").foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Phone inventory")
            .searchable(text: $search, prompt: "Extension, person or serial")
            .toolbar {
                Menu("Sort") {
                    Picker("Sort by", selection: $order) {
                        ForEach(PhoneOrder.allCases) { Text($0.rawValue).tag($0) }
                    }
                }
            }
        }
    }
}
