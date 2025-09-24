import SwiftUI

struct ConversationDetailView: View {
    let conversation: Conversation
    @EnvironmentObject private var conversationStore: ConversationStore
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var notes: String
    
    init(conversation: Conversation) {
        self.conversation = conversation
        _title = State(initialValue: conversation.customTitle ?? conversation.topic)
        _notes = State(initialValue: conversation.notes ?? "")
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Title") {
                    TextField("Conversation title", text: $title)
                        .textInputAutocapitalization(.sentences)
                }
                
                Section("Notes") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 120)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.secondary.opacity(0.2))
                        )
                }
                
                Section("Meta") {
                    Label(conversation.updatedAt.formatted(date: .abbreviated, time: .shortened), systemImage: "clock")
                    Label("Messages \(conversation.messages.count)", systemImage: "ellipsis.bubble")
                    if conversation.isPinned {
                        Label("Pinned", systemImage: "pin.fill")
                    }
                }
            }
            .navigationTitle("Chat Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        conversationStore.updateTitle(for: conversation, title: title)
                        conversationStore.updateNotes(for: conversation, notes: notes)
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    ConversationDetailView(
        conversation: Conversation(
            id: UUID(),
            topic: "Burnout recovery",
            customTitle: "Coping at work",
            notes: "Follow up next week",
            isPinned: true,
            createdAt: .now,
            updatedAt: .now,
            messages: []
        )
    )
    .environmentObject(ConversationStore())
}
