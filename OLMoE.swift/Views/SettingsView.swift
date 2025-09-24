import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var themeManager: ThemeManager
    @EnvironmentObject private var preferences: AppPreferences
    @EnvironmentObject private var conversationStore: ConversationStore
    @State private var showingResetConfirmation = false
    
    var body: some View {
        NavigationStack {
            List {
                appearanceSection
                conversationSection
                responseSection
                notificationSection
                dataSection
                aboutSection
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .alert("Reset saved data?", isPresented: $showingResetConfirmation) {
                Button("Reset", role: .destructive) {
                    conversationStore.clearAll()
                    preferences.memoryEnabled = true
                    preferences.autoSaveChats = true
                    preferences.preferredTone = .friendly
                    preferences.preferredPersonality = .therapist
                    preferences.preferredNotificationHour = 9
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This clears all saved chats and restores default preferences.")
            }
        }
    }
    
    private var appearanceSection: some View {
        Section(header: Text("Appearance")) {
            Toggle(isOn: $themeManager.isDarkMode) {
                Label("Dark Mode", systemImage: themeManager.isDarkMode ? "moon.fill" : "sun.max.fill")
            }
            .toggleStyle(SwitchToggleStyle(tint: .blue))
        }
    }
    
    private var conversationSection: some View {
        Section(header: Text("Conversations"), footer: Text("When memory is off, the assistant treats every chat as a fresh session.")) {
            Toggle("Enable memory", isOn: $preferences.memoryEnabled)
                .toggleStyle(SwitchToggleStyle(tint: .green))
            Toggle("Auto-save new chats", isOn: $preferences.autoSaveChats)
                .toggleStyle(SwitchToggleStyle(tint: .blue))
            if !conversationStore.conversations.isEmpty {
                Button(role: .destructive) {
                    conversationStore.clearAll()
                } label: {
                    Label("Clear saved chats", systemImage: "trash")
                }
            }
        }
    }
    
    private var responseSection: some View {
        Section(header: Text("Assistant Style")) {
            Picker("Tone", selection: $preferences.preferredTone) {
                ForEach(AppPreferences.Tone.allCases) { tone in
                    Text(tone.displayName).tag(tone)
                }
            }
            Picker("Personality", selection: $preferences.preferredPersonality) {
                ForEach(AppPreferences.Personality.allCases) { personality in
                    Text(personality.displayName).tag(personality)
                }
            }
        }
    }
    
    private var notificationSection: some View {
        Section(header: Text("Reminders"), footer: Text("Choose when you’d like gentle check-ins or journaling reminders.")) {
            Stepper(value: $preferences.preferredNotificationHour, in: 6...22) {
                Label("Preferred time: \(formattedNotificationHour)", systemImage: "bell")
            }
        }
    }
    
    private var formattedNotificationHour: String {
        var calendar = Calendar.current
        calendar.locale = Locale.current
        let components = DateComponents(hour: preferences.preferredNotificationHour)
        let date = calendar.date(from: components) ?? Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "h a"
        return formatter.string(from: date)
    }

    private var dataSection: some View {
        Section(header: Text("Data & Privacy")) {
            NavigationLink {
                MemoryListView()
            } label: {
                Label("Saved Memories", systemImage: "tray.full")
            }
            Button(role: .destructive) {
                showingResetConfirmation = true
            } label: {
                Label("Reset chats & preferences", systemImage: "arrow.counterclockwise")
            }
            .tint(.red)
        }
    }
    
    private var aboutSection: some View {
        Section(header: Text("About")) {
            HStack {
                Label("Version", systemImage: "info.circle.fill")
                Spacer()
                Text("1.0.0")
                    .foregroundColor(.secondary)
            }
            HStack {
                Label("Built with", systemImage: "sparkles")
                Spacer()
                Text("OLMoE.swift")
                    .foregroundColor(.secondary)
            }
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(ThemeManager())
        .environmentObject(AppPreferences())
        .environmentObject(ConversationStore())
}
