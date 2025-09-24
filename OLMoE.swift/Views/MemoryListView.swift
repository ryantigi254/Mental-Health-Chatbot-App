import SwiftUI

struct MemoryListView: View {
    @EnvironmentObject private var memoryController: MemoryController
    @EnvironmentObject private var themeManager: ThemeManager

    @State private var searchQuery: String = ""
    @State private var filteredMemories: [MemoryItem] = []
    @State private var showingAddSheet = false
    @State private var showingDeleteAllConfirmation = false

    var body: some View {
        List {
            ForEach(filteredMemories) { memory in
                VStack(alignment: .leading, spacing: 8) {
                    Text(memory.summary)
                        .font(.body)
                    HStack {
                        Text(memory.category.displayName)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(memory.updatedAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 6)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        Task { await memoryController.delete(id: memory.id) }
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $searchQuery)
        .navigationTitle("Memories")
        .onAppear { filteredMemories = memoryController.memories }
        .onChange(of: memoryController.memories) { memories in
            applyFilter(memories: memories)
        }
        .onChange(of: searchQuery) { _ in
            applyFilter(memories: memoryController.memories)
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button {
                        showingAddSheet = true
                    } label: {
                        Label("Add Memory", systemImage: "plus")
                    }

                    Button(role: .destructive) {
                        showingDeleteAllConfirmation = true
                    } label: {
                        Label("Delete All", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showingAddSheet) {
            AddMemoryView()
                .environmentObject(memoryController)
        }
        .alert("Remove all memories?", isPresented: $showingDeleteAllConfirmation) {
            Button("Delete", role: .destructive) {
                Task { await memoryController.clearAll() }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This clears every saved memory. Conversations stay untouched.")
        }
    }

    private func applyFilter(memories: [MemoryItem]) {
        guard !searchQuery.isEmpty else {
            filteredMemories = memories
            return
        }
        let query = searchQuery.lowercased()
        filteredMemories = memories.filter { item in
            item.summary.lowercased().contains(query) ||
            item.tags.contains { $0.lowercased().contains(query) }
        }
    }
}

#Preview {
    NavigationStack {
        MemoryListView()
            .environmentObject(MemoryController())
            .environmentObject(ThemeManager())
    }
}
