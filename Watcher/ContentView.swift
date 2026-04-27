import SwiftUI

struct ContentView: View {
    @Environment(PhoneSession.self) private var phone

    var body: some View {
        NavigationStack {
            List {
                watchStatusSection
                lastEventSection
                emergencyContactSection
            }
            .navigationTitle("Watcher")
        }
    }

    // MARK: - Sections

    private var watchStatusSection: some View {
        Section("Watch Connection") {
            HStack {
                Circle()
                    .fill(phone.isWatchReachable ? Color.green : Color.red)
                    .frame(width: 10, height: 10)
                Text(phone.isWatchReachable ? "Watch connected" : "Watch not reachable")
                    .foregroundColor(.secondary)
            }
            HStack {
                Text("Session state")
                Spacer()
                Text(phone.watchSessionState.rawValue.capitalized)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var lastEventSection: some View {
        Section("Last Event") {
            if let event = phone.lastEvent {
                VStack(alignment: .leading, spacing: 4) {
                    Text(event.timestamp)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("HR baseline: \(Int(event.telemetry.hrBaseline)) BPM")
                    Text(String(format: "Max impact: %.1f g",
                                event.telemetry.motionFeatures.maxImpact))
                    if let loc = event.location {
                        Text(String(format: "Location: %.4f, %.4f",
                                    loc.lat, loc.lng))
                    }
                }
            } else {
                Text("No events yet")
                    .foregroundColor(.secondary)
            }
        }
    }

    @State private var emergencyContact = ""
    @State private var isEditingContact = false

    private var emergencyContactSection: some View {
        Section("Emergency Contact") {
            HStack {
                if isEditingContact {
                    TextField("Phone number", text: $emergencyContact)
                        .keyboardType(.phonePad)
                    Button("Save") {
                        UserDefaults.standard.set(emergencyContact, forKey: "emergencyContact")
                        isEditingContact = false
                    }
                } else {
                    Text(emergencyContact.isEmpty
                         ? "Not configured"
                         : emergencyContact)
                    .foregroundColor(emergencyContact.isEmpty ? .secondary : .primary)
                    Spacer()
                    Button("Edit") { isEditingContact = true }
                }
            }
        }
        .onAppear {
            emergencyContact = UserDefaults.standard.string(forKey: "emergencyContact") ?? ""
        }
    }
}

#Preview {
    ContentView()
        .environment(PhoneSession())
}
