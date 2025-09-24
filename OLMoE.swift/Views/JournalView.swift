import SwiftUI
#if os(iOS)
import UIKit
#endif

struct JournalView: View {
    @StateObject private var store = JournalStore()
    @State private var entryText: String = ""
    @State private var selectedMood: JournalMood = .calm
    @FocusState private var isEditorFocused: Bool
    @EnvironmentObject private var themeManager: ThemeManager
    
    fileprivate static let entryFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
    
    private var gradientBackground: LinearGradient {
        let lightColors = [Color(hex: "E9F0FF"), Color(hex: "FDFCFF"), Color(hex: "F5EAF7")]
        let darkColors = [Color(hex: "0F172A"), Color(hex: "1F2937"), Color(hex: "0B1120")]
        return LinearGradient(
            colors: themeManager.isDarkMode ? darkColors : lightColors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    private var canSave: Bool {
        !entryText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                composer
                entriesSection
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 32)
        }
        .background(
            gradientBackground
                .ignoresSafeArea()
        )
    }
    
    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Daily Journal")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
            Text("A gentle space to capture your reflections, track moods, and notice the small wins.")
                .font(.callout)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    private var composer: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("How are you feeling right now?")
                .font(.headline)
                .foregroundColor(.primary)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(JournalMood.allCases) { mood in
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                selectedMood = mood
                            }
                        }) {
                            VStack(spacing: 6) {
                                Image(systemName: mood.symbolName)
                                    .font(.system(size: 22, weight: .semibold))
                                Text(mood.title)
                                    .font(.footnote)
                                    .fontWeight(.semibold)
                            }
                            .foregroundColor(selectedMood == mood ? .white : .primary.opacity(0.8))
                            .padding(.vertical, 12)
                            .padding(.horizontal, 18)
                            .background(
                                ZStack {
                                    if selectedMood == mood {
                                        LinearGradient(
                                            colors: [mood.accentColor, mood.accentColor.opacity(0.7)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    } else {
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .fill(Color.white.opacity(themeManager.isDarkMode ? 0.05 : 0.22))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                                    .stroke(Color.white.opacity(themeManager.isDarkMode ? 0.08 : 0.3), lineWidth: 0.8)
                                            )
                                    }
                                }
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .shadow(color: mood.accentColor.opacity(selectedMood == mood ? 0.4 : 0.0), radius: 10, x: 0, y: 6)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
            
            VStack(alignment: .leading, spacing: 12) {
                Text("What's on your mind?")
                    .font(.headline)
                
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $entryText)
                        .focused($isEditorFocused)
                        .frame(minHeight: 140)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 16)
                        .background(Color(.systemBackground).opacity(themeManager.isDarkMode ? 0.35 : 0.9))
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(Color.white.opacity(themeManager.isDarkMode ? 0.12 : 0.25), lineWidth: 1)
                        )
                    
                    if entryText.isEmpty {
                        Text("Write freely — your thoughts stay on this device.")
                            .font(.callout)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 20)
                    }
                }
            }
            
            Button(action: saveEntry) {
                Label("Save reflection", systemImage: "sparkle")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(alignment: .center) {
                        if canSave {
                            LinearGradient(colors: [selectedMood.accentColor, selectedMood.accentColor.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        } else {
                            Color.gray.opacity(0.3)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .foregroundColor(canSave ? .white : .secondary)
            }
            .buttonStyle(.plain)
            .disabled(!canSave)
        }
        .padding(24)
        .liquidGlass(
            cornerRadius: 32,
            tint: themeManager.isDarkMode ? Color.white.opacity(0.06) : Color.white.opacity(0.3),
            shadowOpacity: themeManager.isDarkMode ? 0.3 : 0.15
        )
    }
    
    private var entriesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Recent reflections")
                .font(.headline)
                .foregroundColor(.primary)
            
            if store.entries.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("No entries yet")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Text("Capture a short note about how you're feeling today. Looking back over time can reveal helpful patterns.")
                        .font(.callout)
                        .foregroundColor(.secondary)
                }
                .padding(24)
                .liquidGlass(
                    cornerRadius: 28,
                    tint: themeManager.isDarkMode ? Color.white.opacity(0.04) : Color.white.opacity(0.25),
                    shadowOpacity: themeManager.isDarkMode ? 0.22 : 0.12
                )
            } else {
                LazyVStack(spacing: 18) {
                    ForEach(store.entries) { entry in
                        JournalEntryCard(
                            entry: entry,
                            isDarkMode: themeManager.isDarkMode,
                            deleteAction: { delete(entry) }
                        )
                    }
                }
            }
        }
    }
    
    private func saveEntry() {
        store.addEntry(mood: selectedMood, text: entryText)
        entryText = ""
        isEditorFocused = false
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
    
    private func delete(_ entry: JournalEntry) {
        withAnimation(.easeInOut) {
            store.deleteEntry(entry)
        }
    }
    
    private func formattedDate(_ date: Date) -> String {
        JournalView.entryFormatter.string(from: date)
    }
}

private struct JournalEntryCard: View {
    let entry: JournalEntry
    let isDarkMode: Bool
    let deleteAction: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                Label(entry.mood.title, systemImage: entry.mood.symbolName)
                    .labelStyle(.titleAndIcon)
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 12)
                    .background(
                        Capsule(style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [entry.mood.accentColor, entry.mood.accentColor.opacity(0.65)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
                
                Spacer()
                
                Text(JournalView.entryFormatter.string(from: entry.createdAt))
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            
            Text(entry.text)
                .font(.body)
                .foregroundColor(.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            
            HStack {
                Spacer()
                Button(role: .destructive, action: deleteAction) {
                    Label("Delete", systemImage: "trash")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.red.opacity(isDarkMode ? 0.75 : 0.9))
            }
        }
        .padding(24)
        .liquidGlass(
            cornerRadius: 30,
            tint: entry.mood.accentColor.opacity(isDarkMode ? 0.18 : 0.35),
            shadowOpacity: isDarkMode ? 0.32 : 0.18
        )
    }
}

#Preview {
    JournalView()
        .environmentObject(ThemeManager())
}
