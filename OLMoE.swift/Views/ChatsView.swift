import SwiftUI

struct ChatsView: View {
    @EnvironmentObject private var conversationStore: ConversationStore
    @EnvironmentObject private var themeManager: ThemeManager
    @EnvironmentObject private var preferences: AppPreferences
    @EnvironmentObject private var memoryController: MemoryController
    
    var openConversation: (Conversation) -> Void
    var startNewChat: () -> Void
    
    @State private var searchText: String = ""
    @State private var showingDetailSheet = false
    @State private var selectedConversationID: UUID?
    @State private var showingDeleteAlert = false
    @State private var conversationPendingDeletion: Conversation?
    
    private var backgroundGradient: LinearGradient {
        let lightColors = [Color(hex: "F3F7FF"), Color(hex: "FFF9F8"), Color(hex: "F2F5FF")]
        let darkColors = [Color(hex: "0F172A"), Color(hex: "1C2333"), Color(hex: "111827")]
        return LinearGradient(
            colors: themeManager.isDarkMode ? darkColors : lightColors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    private var filteredConversations: [Conversation] {
        guard !searchText.isEmpty else { return conversationStore.conversations }
        return conversationStore.conversations.filter { conversation in
            let haystack = [conversation.displayTitle, conversation.topic, conversation.notes ?? "", conversation.lastMessagePreview]
                .joined(separator: " ")
                .lowercased()
            return haystack.contains(searchText.lowercased())
        }
    }
    
    private var pinnedConversations: [Conversation] {
        filteredConversations.filter { $0.isPinned }
    }
    
    private var regularConversations: [Conversation] {
        filteredConversations.filter { !$0.isPinned }
    }
    
    private var memoryHighlights: [MemoryItem] {
        Array(memoryController.memories.prefix(3))
    }
    
    private var selectedConversation: Conversation? {
        guard let id = selectedConversationID else { return nil }
        return conversationStore.conversation(for: id)
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                content
                footer
            }
            .padding(.horizontal, 24)
            .padding(.top, 32)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(backgroundGradient.ignoresSafeArea())
            .navigationTitle("Chats")
            .navigationBarTitleDisplayMode(.inline)
        }
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search conversations")
        .sheet(isPresented: $showingDetailSheet, onDismiss: { selectedConversationID = nil }) {
            if let conversation = selectedConversation {
                ConversationDetailView(conversation: conversation)
                    .environmentObject(conversationStore)
            }
        }
        .alert(alertTitle, isPresented: $showingDeleteAlert, actions: {
            Button(alertConfirmTitle, role: .destructive) {
                if let conversation = conversationPendingDeletion {
                    conversationStore.deleteConversation(conversation)
                } else {
                    conversationStore.clearAll()
                }
                conversationPendingDeletion = nil
            }
            Button("Cancel", role: .cancel) { }
        }, message: {
            Text(alertMessage)
        })
    }
    
    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Saved Chats")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
            Text("Pin favourites, jot quick notes, or jump back into an ongoing conversation.")
                .font(.callout)
                .foregroundColor(.secondary)
            if !preferences.autoSaveChats {
                Label("Auto-save is off. Turn it on in Settings to capture new chats automatically.", systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundColor(.orange)
                    .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    @ViewBuilder
    private var content: some View {
        if filteredConversations.isEmpty {
            emptyState
        } else {
            ScrollView {
                VStack(spacing: 24) {
                    if !memoryHighlights.isEmpty {
                        sectionHeader(title: "Memories")
                        memoryHighlightList(memoryHighlights)
                    }
                    if !pinnedConversations.isEmpty {
                        sectionHeader(title: "Pinned")
                        conversationList(pinnedConversations)
                    }
                    if !regularConversations.isEmpty {
                        sectionHeader(title: pinnedConversations.isEmpty ? "Conversations" : "Recent")
                        conversationList(regularConversations)
                    }
                }
                .padding(.top, 16)
            }
        }
    }
    
    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "text.bubble")
                .font(.system(size: 44))
                .foregroundColor(.secondary)
            Text(searchText.isEmpty ? "No saved conversations yet" : "No matches found")
                .font(.headline)
            Text(searchText.isEmpty ? "Start chatting and we’ll save your sessions automatically with a topic based on the first message." : "Try a different search term or clear the filter to see all conversations.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
        .liquidGlass(
            cornerRadius: 28,
            tint: themeManager.isDarkMode ? Color.white.opacity(0.05) : Color.white.opacity(0.28),
            shadowOpacity: themeManager.isDarkMode ? 0.25 : 0.15
        )
        .padding(.top, 40)
    }
    
    private func sectionHeader(title: String) -> some View {
        HStack {
            Text(title)
                .font(.headline)
                .foregroundColor(.secondary)
            Spacer()
        }
        .padding(.horizontal, 4)
    }
    
    private func memoryHighlightList(_ memories: [MemoryItem]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(memories) { memory in
                VStack(alignment: .leading, spacing: 6) {
                    Text(memory.summary)
                        .font(.subheadline)
                    HStack {
                        Text(memory.category.displayName)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(memory.updatedAt.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(18)
                .liquidGlass(cornerRadius: 22, tint: themeManager.isDarkMode ? Color.white.opacity(0.04) : Color.white.opacity(0.22), shadowOpacity: themeManager.isDarkMode ? 0.18 : 0.12)
            }
        }
    }

    private func conversationList(_ conversations: [Conversation]) -> some View {
        VStack(spacing: 18) {
            ForEach(conversations) { conversation in
                Button(action: { openConversation(conversation) }) {
                    conversationCard(conversation)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button {
                        conversationStore.togglePinned(conversation)
                    } label: {
                        Label(conversation.isPinned ? "Unpin" : "Pin", systemImage: "pin")
                    }
                    Button {
                        selectedConversationID = conversation.id
                        showingDetailSheet = true
                    } label: {
                        Label("Edit Details", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        conversationPendingDeletion = conversation
                        showingDeleteAlert = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        conversationPendingDeletion = conversation
                        showingDeleteAlert = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
                .swipeActions(edge: .leading) {
                    Button {
                        conversationStore.togglePinned(conversation)
                    } label: {
                        Label(conversation.isPinned ? "Unpin" : "Pin", systemImage: conversation.isPinned ? "pin.slash" : "pin")
                    }
                    .tint(.orange)
                }
            }
        }
    }
    
    private var alertTitle: String {
        conversationPendingDeletion == nil ? "Clear all conversations?" : "Delete conversation?"
    }
    
    private var alertConfirmTitle: String {
        conversationPendingDeletion == nil ? "Clear" : "Delete"
    }
    
    private var alertMessage: String {
        conversationPendingDeletion == nil ? "This removes every saved chat from your device." : "This will remove the chat from your saved conversations."
    }
    
    private func conversationCard(_ conversation: Conversation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(conversation.displayTitle)
                    .font(.headline)
                    .foregroundColor(.primary)
                if conversation.isPinned {
                    Image(systemName: "pin.fill")
                        .foregroundColor(.orange)
                }
                Spacer()
                Label(
                    conversation.updatedAt.formatted(date: .abbreviated, time: .shortened),
                    systemImage: "clock"
                )
                .font(.footnote)
                .foregroundColor(.secondary)
            }
            
            if let notes = conversation.notes, !notes.isEmpty {
                Text(notes)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            } else if !conversation.lastMessagePreview.isEmpty {
                Text(conversation.lastMessagePreview)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            
            HStack(spacing: 12) {
                Label("Messages \(conversation.messages.count)", systemImage: "ellipsis.bubble")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                Spacer()
                Button {
                    selectedConversationID = conversation.id
                    showingDetailSheet = true
                } label: {
                    Label("Details", systemImage: "slider.horizontal.3")
                        .labelStyle(.iconOnly)
                        .font(.subheadline)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(24)
        .liquidGlass(
            cornerRadius: 28,
            tint: themeManager.isDarkMode ? Color.white.opacity(0.04) : Color.white.opacity(0.22),
            shadowOpacity: themeManager.isDarkMode ? 0.28 : 0.16
        )
    }
    
    private var footer: some View {
        VStack(spacing: 16) {
            Button(action: startNewChat) {
                Label("Start New Chat", systemImage: "plus.bubble")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        LinearGradient(
                            colors: [Color.blue.opacity(0.9), Color.purple.opacity(0.8)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .foregroundColor(.white)
            }
            .buttonStyle(.plain)
            
            if conversationStore.conversations.isEmpty == false {
                Button(role: .destructive) {
                    conversationPendingDeletion = nil
                    showingDeleteAlert = true
                } label: {
                    Label("Clear All Chats", systemImage: "trash")
                        .font(.subheadline)
                }
                .buttonStyle(.borderless)
                .foregroundColor(.red)
                .tint(.clear)
                .padding(.top, 4)
            }
        }
        .padding(.top, 32)
    }
}

#Preview {
    ChatsView(
        openConversation: { _ in },
        startNewChat: {}
    )
    .environmentObject(ConversationStore())
    .environmentObject(ThemeManager())
}
