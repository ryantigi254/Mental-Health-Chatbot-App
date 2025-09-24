import SwiftUI

struct AddMemoryView: View {
    @EnvironmentObject private var memoryController: MemoryController
    @Environment(\.dismiss) private var dismiss

    @State private var summary: String = ""
    @State private var selectedCategory: MemoryCategory = .other
    @State private var tagsText: String = ""
    @State private var confidence: Double = 0.7
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Summary") {
                    TextEditor(text: $summary)
                        .frame(minHeight: 120)
                }

                Section("Category") {
                    Picker("Category", selection: $selectedCategory) {
                        ForEach(MemoryCategory.allCases) { category in
                            Text(category.displayName).tag(category)
                        }
                    }
                }

                Section("Tags (comma separated)") {
                    TextField("e.g. wellness, morning", text: $tagsText)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                }

                Section("Confidence") {
                    Slider(value: $confidence, in: 0.5...1.0, step: 0.05) {
                        Text("Confidence")
                    }
                    Text(String(format: "%.2f", confidence))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Add Memory")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(isSaving)
                }
            }
        }
    }

    private func save() {
        let trimmedSummary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedSummary.isEmpty else {
            errorMessage = "Summary cannot be empty."
            return
        }

        isSaving = true
        errorMessage = nil

        let tags = tagsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }

        let item = MemoryItem(
            category: selectedCategory,
            summary: trimmedSummary,
            tags: tags,
            sourceMessageID: nil,
            createdAt: Date(),
            lastAccessedAt: Date(),
            updatedAt: Date(),
            confidence: confidence,
            isPinned: false
        )

        Task {
            await memoryController.add(item)
            await MainActor.run {
                isSaving = false
                dismiss()
            }
        }
    }
}

#Preview {
    AddMemoryView()
        .environmentObject(MemoryController())
}
