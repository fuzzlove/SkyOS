import Contacts
import MessageUI
import SwiftUI
import UIKit

struct PhoneBridgeAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var number = ""
    @State private var status = "SKYOS can start calls through iOS, but cannot fully proxy cellular audio or replace the native Phone app without restricted/private APIs."
    @State private var contacts: [PhoneContactRow] = []
    @State private var selectedTab = 2

    var body: some View {
        TabView(selection: $selectedTab) {
            recents
                .tabItem { Label("Recents", systemImage: "clock.fill") }
                .tag(0)
            contactsView
                .tabItem { Label("Contacts", systemImage: "person.crop.circle.fill") }
                .tag(1)
            dialer
                .tabItem { Label("Dialer", systemImage: "circle.grid.3x3.fill") }
                .tag(2)
            voicemail
                .tabItem { Label("Voicemail", systemImage: "recordingtape") }
                .tag(3)
            phoneSettings
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(4)
        }
    }

    private var recents: some View {
        List {
            Section("SKYOS-Local Call History") {
                if runtime.state.callHistory.isEmpty {
                    Text("No SKYOS-local call history yet.")
                        .foregroundStyle(.secondary)
                }
                ForEach(runtime.state.callHistory) { entry in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.displayName ?? entry.number)
                        Text("\(entry.direction) - \(entry.status) - \(entry.createdAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section("Unsupported") {
                Text("Incoming call mirroring and native recents are unsupported in this App Store-safe build.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var contactsView: some View {
        List {
            Section("Contacts") {
                Button("Request Contacts Permission") {
                    Task { await loadContacts() }
                }
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(contacts) { contact in
                    Button {
                        number = contact.primaryNumber
                        selectedTab = 2
                    } label: {
                        VStack(alignment: .leading) {
                            Text(contact.name)
                            Text(contact.primaryNumber)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private var dialer: some View {
        VStack(spacing: 18) {
            TextField("Number", text: $number)
                .keyboardType(.phonePad)
                .textFieldStyle(.roundedBorder)
                .font(.title2.monospacedDigit())
                .padding(.horizontal)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ForEach(["1","2","3","4","5","6","7","8","9","+","0","Del"], id: \.self) { key in
                    Button {
                        pressDialKey(key)
                    } label: {
                        Text(key)
                            .font(.title2.weight(.semibold))
                            .frame(width: 72, height: 54)
                    }
                    .buttonStyle(.bordered)
                }
            }
            Button {
                startCall()
            } label: {
                Label("Call", systemImage: "phone.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
            .padding(.horizontal)
            Text(status)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Spacer()
        }
        .padding(.top)
    }

    private var voicemail: some View {
        ContentUnavailableView(
            "Voicemail Unavailable",
            systemImage: "recordingtape",
            description: Text("iOS does not provide an App Store-safe API for SKYOS to proxy voicemail.")
        )
    }

    private var phoneSettings: some View {
        List {
            Section("Supported Behavior") {
                Text("Dialer launches the native iOS call confirmation through tel://NUMBER.")
                Text("Contacts are displayed only after Contacts permission is granted.")
                Text("Recents are SKYOS-local only.")
            }
            Section("Unsupported") {
                Text("Full cellular audio proxying, incoming call mirroring, voicemail access, and replacing the native Phone app require restricted/private APIs and are not included in the App Store-safe build.")
            }
            #if SKYOS_RESEARCH_PHONE_BRIDGE
            Section("Research Build") {
                Text("Experimental phone bridging is compiled behind SKYOS_RESEARCH_PHONE_BRIDGE and must not be included in App Store builds.")
                    .foregroundStyle(.orange)
            }
            #endif
        }
    }

    private func pressDialKey(_ key: String) {
        if key == "Del" {
            if number.isEmpty == false { number.removeLast() }
        } else {
            number.append(key)
        }
    }

    private func startCall() {
        let cleaned = number.filter { "+0123456789".contains($0) }
        guard cleaned.isEmpty == false else {
            status = "Enter a number first."
            return
        }
        guard let url = URL(string: "tel://\(cleaned)"),
              UIApplication.shared.canOpenURL(url) else {
            status = "Phone handoff is unavailable."
            runtime.recordPhoneCall(number: cleaned, status: "Unavailable")
            return
        }
        UIApplication.shared.open(url)
        status = "Opening iOS call confirmation."
        runtime.recordPhoneCall(number: cleaned, status: "Handoff requested")
    }

    private func loadContacts() async {
        let label = await runtime.requestPermission(.contacts, for: .phone, purpose: "Display contacts inside SKYOS Phone.")
        guard label == .granted else {
            status = "Contacts access is off. SKYOS Phone will keep contacts hidden."
            contacts = []
            return
        }
        contacts = fetchContacts()
        status = contacts.isEmpty ? "No contacts returned." : "Loaded authorized contacts."
    }

    private func fetchContacts() -> [PhoneContactRow] {
        let store = CNContactStore()
        let keys = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactPhoneNumbersKey] as [CNKeyDescriptor]
        let request = CNContactFetchRequest(keysToFetch: keys)
        var rows: [PhoneContactRow] = []
        try? store.enumerateContacts(with: request) { contact, _ in
            guard let number = contact.phoneNumbers.first?.value.stringValue else { return }
            let name = "\(contact.givenName) \(contact.familyName)".trimmingCharacters(in: .whitespaces)
            rows.append(PhoneContactRow(name: name.isEmpty ? number : name, primaryNumber: number))
        }
        return rows
    }
}

private struct PhoneContactRow: Identifiable {
    let id = UUID()
    var name: String
    var primaryNumber: String
}

struct MessagesBridgeAppView: View {
    @State private var isShowingComposer = false
    @State private var bodyText = ""

    var body: some View {
        Form {
            Section("Messages") {
                TextField("Message", text: $bodyText, axis: .vertical)
                Button("Compose Message") {
                    isShowingComposer = MFMessageComposeViewController.canSendText()
                }
                Text("Messages are composed through Apple's confirmation UI.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .sheet(isPresented: $isShowingComposer) {
            MessageComposer(bodyText: bodyText)
        }
    }
}

struct MessageComposer: UIViewControllerRepresentable {
    let bodyText: String

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let controller = MFMessageComposeViewController()
        controller.body = bodyText
        controller.messageComposeDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: MFMessageComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            Task { @MainActor in
                controller.dismiss(animated: true)
            }
        }
    }
}

struct MailBridgeAppView: View {
    @State private var isShowingComposer = false
    @State private var subject = ""
    @State private var bodyText = ""

    var body: some View {
        Form {
            Section("Mail") {
                TextField("Subject", text: $subject)
                TextField("Body", text: $bodyText, axis: .vertical)
                Button("Compose Mail") {
                    isShowingComposer = MFMailComposeViewController.canSendMail()
                }
                Text("Mail is composed through Apple's confirmation UI.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .sheet(isPresented: $isShowingComposer) {
            MailComposer(subject: subject, bodyText: bodyText)
        }
    }
}

struct MailComposer: UIViewControllerRepresentable {
    let subject: String
    let bodyText: String

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let controller = MFMailComposeViewController()
        controller.setSubject(subject)
        controller.setMessageBody(bodyText, isHTML: false)
        controller.mailComposeDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            Task { @MainActor in
                controller.dismiss(animated: true)
            }
        }
    }
}

struct CodeRunnerAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var script = """
    skyosLog("Hello from SKYOS JavaScript");
    skyosWrite("/var/mobile/SKYOSCode/hello.txt", "Saved from sandboxed SKYOS code");
    "done";
    """
    @State private var output = "JavaScript modules can write only to /var/mobile/SKYOSCode."

    var body: some View {
        VStack(spacing: 12) {
            TextEditor(text: $script)
                .font(.system(.body, design: .monospaced))
                .frame(minHeight: 220)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(.secondary.opacity(0.3)))
            Button("Run SKYOS Code") {
                output = runtime.runSKYOSJavaScript(script)
            }
            .buttonStyle(.borderedProminent)
            ScrollView {
                Text(output)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
    }
}
