import SwiftUI
import UIKit

@main
@MainActor
struct PhoneInventoryApp: App {
    @StateObject private var store = PhoneStore()
    var body: some Scene {
        WindowGroup {
            Group {
                if store.account == nil { SignInView() }
                else { PhoneListView() }
            }
            .environmentObject(store)
            .tint(Color(red: 0, green: 0.47, blue: 0.55))
        }
    }
}

@MainActor final class PhoneStore: ObservableObject {
    @Published private(set) var account: Account?
    @Published private(set) var phones: [Phone] = []
    @Published private(set) var busy = false
    @Published var error: String?
    @Published private(set) var lastUpdated: Date?
    private var api: PhoneAPI?
    private var generation = UUID()

    func signIn(server: String, email: String, password: String) async {
        guard !busy else { return }
        busy = true; error = nil
        defer { busy = false }
        do {
            let client = PhoneAPI(baseURL: try ServerAddress.validate(server))
            let user = try await client.signIn(email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password)
            let records = try await client.phones()
            api = client; account = user; phones = records; lastUpdated = Date(); generation = UUID()
            UserDefaults.standard.set(server, forKey: "phoneServer")
        } catch { self.error = readable(error) }
    }
    func refresh() async {
        guard !busy, let api else { return }
        let current = generation
        busy = true; error = nil
        defer { busy = false }
        do {
            let user = try await api.account()
            let records = try await api.phones()
            guard generation == current else { return }
            account = user; phones = records; lastUpdated = Date()
        } catch {
            guard generation == current else { return }
            if case APIError.signedOut = error { clear() }
            self.error = readable(error)
        }
    }
    func signOut() async {
        let client = api
        clear()
        await client?.signOut()
    }
    private func clear() { generation = UUID(); account = nil; phones = []; lastUpdated = nil; api = nil }
    private func readable(_ error: Error) -> String {
        guard let urlError = error as? URLError else { return error.localizedDescription }
        switch urlError.code {
        case .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateHasUnknownRoot, .secureConnectionFailed:
            return "The server's HTTPS certificate is not trusted. Ask IT to configure a trusted certificate on this iPhone. Certificate validation is enabled."
        case .cannotConnectToHost, .cannotFindHost, .timedOut, .notConnectedToInternet, .networkConnectionLost:
            return "Cannot reach DeviceDesk. Connect to your organization's Wi-Fi or approved VPN, allow Local Network access in iPhone Settings, and confirm the server is online."
        default: return urlError.localizedDescription
        }
    }
}

@MainActor
struct SignInView: View {
    @EnvironmentObject private var store: PhoneStore
    @State private var server = UserDefaults.standard.string(forKey: "phoneServer") ?? ServerAddress.initial
    @State private var email = ""
    @State private var password = ""
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "phone.fill").font(.largeTitle).foregroundStyle(.teal)
                        Text("Phone inventory").font(.largeTitle.bold())
                        Text("Your extensions. Your directory.").foregroundStyle(.secondary)
                    }.padding(.vertical, 18)
                }
                Section("Sign in to DeviceDesk") {
                    TextField("Email", text: $email).textContentType(.username).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Password", text: $password).textContentType(.password)
                    Button { Task { await store.signIn(server: server, email: email, password: password); password = "" } } label: {
                        HStack { Spacer(); if store.busy { ProgressView() }; Text(store.busy ? "Signing in…" : "Sign in").bold(); Spacer() }
                    }.disabled(store.busy || email.trimmingCharacters(in: .whitespaces).isEmpty || password.isEmpty)
                }.disabled(store.busy)
                Section("Server") {
                    TextField("HTTPS server address", text: $server).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().disabled(store.busy)
                    Text("Use the same account as DeviceDesk. Phone inventory only; your general inventory is not included.").font(.footnote).foregroundStyle(.secondary)
                }
                if let message = store.error { Section { Text(message).foregroundStyle(.red).accessibilityLabel("Error. " + message) } }
            }
            .navigationTitle("DeviceDesk Phones").navigationBarTitleDisplayMode(.inline)
        }
    }
}

@MainActor
struct PhoneListView: View {
    @EnvironmentObject private var store: PhoneStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var search = ""
    @State private var order: PhoneOrder = .ext
    @State private var ascending = true
    @State private var showAccount = false
    private var duplicateSerials: Set<String> {
        Set(Dictionary(grouping: store.phones, by: { $0.serial.trimmingCharacters(in: .whitespaces).lowercased() }).filter { !$0.key.isEmpty && $0.value.count > 1 }.keys)
    }
    private var results: [Phone] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.phones.filter { phone in
            query.isEmpty || [phone.person, phone.extension, phone.model, phone.serial, phone.instanceId].contains { $0.localizedCaseInsensitiveContains(query) }
        }.sorted { lhs, rhs in
            let result = order.value(lhs).localizedStandardCompare(order.value(rhs))
            if result == .orderedSame { return lhs.id < rhs.id }
            return ascending ? result == .orderedAscending : result == .orderedDescending
        }
    }
    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(results.count) phones").font(.title2.bold())
                            Text("Live phone inventory").font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if store.busy { ProgressView() }
                        else { Image(systemName: "phone.fill").font(.title2).foregroundStyle(.teal) }
                    }.padding(.vertical, 8)
                    if let updated = store.lastUpdated { Text("Updated \(updated.formatted(date: .omitted, time: .shortened))").font(.caption).foregroundStyle(.secondary) }
                }
                if let message = store.error { Section { Text(message).foregroundStyle(.red) } }
                if results.isEmpty {
                    Section { VStack(alignment: .leading, spacing: 8) { Text(search.isEmpty ? "No phones yet" : "No matching phones").font(.headline); Text("Pull down to refresh, or change your search.").foregroundStyle(.secondary) }.padding(.vertical) }
                }
                ForEach(results) { phone in
                    NavigationLink {
                        PhoneDetailView(phoneID: phone.id, duplicate: duplicateSerials.contains(phone.serial.trimmingCharacters(in: .whitespaces).lowercased()))
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "phone.fill").foregroundStyle(.teal).frame(width: 36, height: 42).background(.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                            VStack(alignment: .leading, spacing: 5) {
                                Text(phone.person.isEmpty ? "Unnamed extension" : phone.person).font(.headline)
                                Text(phone.model).font(.subheadline).foregroundStyle(.secondary)
                                if duplicateSerials.contains(phone.serial.trimmingCharacters(in: .whitespaces).lowercased()) { Label("Duplicate serial", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange) }
                            }
                            Spacer(minLength: 2)
                            Text(phone.extension).font(.headline.monospacedDigit()).foregroundStyle(.teal)
                        }.padding(.vertical, 5)
                    }
                }
            }
            .navigationTitle("Phone inventory")
            .searchable(text: $search, prompt: "Extension, person or serial")
            .refreshable { await store.refresh() }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { Button { showAccount = true } label: { Image(systemName: "person.crop.circle") }.accessibilityLabel("Account") }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Picker("Sort by", selection: $order) { ForEach(PhoneOrder.allCases) { Text($0.rawValue).tag($0) } }
                        Toggle("Ascending", isOn: $ascending)
                    } label: { Image(systemName: "arrow.up.arrow.down") }.accessibilityLabel("Sort phones")
                }
            }
            .sheet(isPresented: $showAccount) { NavigationStack { Form {
                Section("Signed in") { Text(store.account?.email ?? ""); LabeledContent("Role", value: store.account?.role ?? "") }
                Section { Text("Phone passwords are available only to Admin accounts.").font(.footnote); Button("Sign out", role: .destructive) { showAccount = false; Task { await store.signOut() } } }
            }.navigationTitle("Account").toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showAccount = false } } } } }
        }
        .onChange(of: scenePhase) { phase in if phase == .active { Task { await store.refresh() } } }
    }
}

@MainActor
struct PhoneDetailView: View {
    @EnvironmentObject private var store: PhoneStore
    let phoneID: String
    let duplicate: Bool
    @State private var revealPassword = false
    @Environment(\.scenePhase) private var scenePhase
    private var phone: Phone? { store.phones.first { $0.id == phoneID } }
    var body: some View {
        Form {
            if let phone {
                Section("Extension") {
                    DetailRow(title: "Extension", value: phone.extension)
                    DetailRow(title: "Assigned extension name", value: phone.person)
                }
                Section("Device") {
                    DetailRow(title: "Model", value: phone.model)
                    DetailRow(title: "Serial number", value: phone.serial)
                    DetailRow(title: "Instance ID", value: phone.instanceId)
                    DetailRow(title: "Clinic", value: phone.clinic ?? "Unassigned")
                    if duplicate { Label("This serial is used by another phone record.", systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
                }
                if store.account?.isAdmin == true {
                    Section("Password · Admin only") {
                        if let password = phone.password, !password.isEmpty {
                            HStack { Text(revealPassword ? password : "••••••••").font(.body.monospaced()).textSelection(.enabled); Spacer(); Button { revealPassword.toggle() } label: { Image(systemName: revealPassword ? "eye.slash" : "eye") }.accessibilityLabel(revealPassword ? "Hide password" : "Show password") }
                        } else { Text("No password recorded").foregroundStyle(.secondary) }
                    }
                }
            } else { Text("This phone is no longer in the inventory.").foregroundStyle(.secondary) }
        }
        .navigationTitle("Phone details").navigationBarTitleDisplayMode(.inline)
        .onDisappear { revealPassword = false }
        .onChange(of: scenePhase) { if $0 != .active { revealPassword = false } }
        .privacySensitive()
    }
}

@MainActor
private struct DetailRow: View {
    let title: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) { Text(title).font(.caption).foregroundStyle(.secondary); Text(value.isEmpty ? "—" : value).textSelection(.enabled) }.padding(.vertical, 3)
    }
}
