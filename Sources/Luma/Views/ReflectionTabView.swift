import SwiftUI

struct ReflectionTabView: View {
    @EnvironmentObject private var hapticsManager: HapticsManager
    @EnvironmentObject private var reflectionStore: ReflectionStore
    @Environment(\.appTheme) private var appTheme
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false

    @State private var expandedIDs: Set<String> = []
    @State private var entryToDelete: ReflectionEntry?
    @State private var showDeleteConfirm = false
    @State private var editingEntryID: String?
    @State private var editingDraft = ""

    private var cardColor: Color {
        highContrastEnabled ? Color(.systemBackground) : appTheme.secondaryGroupedBackground
    }

    private var borderColor: Color {
        highContrastEnabled ? Color.primary.opacity(0.7) : appTheme.separatorColor
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerSection
                if reflectionStore.entries.isEmpty {
                    emptyState
                } else {
                    entriesList
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 36)
            .centeredContentWidth()
        }
        .confirmationDialog(
            "Delete this reflection?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let entry = entryToDelete {
                    hapticsManager.lightTap()
                    reflectionStore.delete(id: entry.id)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This cannot be undone.")
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Reflections")
                .font(.largeTitle.bold())
            if reflectionStore.entries.isEmpty {
                Text("Your daily reflections will appear here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                let count = reflectionStore.entries.count
                Text(count == 1 ? "1 entry" : "\(count) entries")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "note.text")
                .font(.system(size: 48))
                .foregroundStyle(appTheme.accentColor.opacity(0.5))

            VStack(spacing: 6) {
                Text("No reflections yet")
                    .font(.headline)
                Text("Write your first reflection on the Home tab. It will appear here with the date.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
        .padding(.horizontal, 20)
    }

    // MARK: - Entries List

    private var entriesList: some View {
        VStack(spacing: 12) {
            ForEach(reflectionStore.entries) { entry in
                entryCard(entry)
            }
        }
    }

    private func entryCard(_ entry: ReflectionEntry) -> some View {
        let isEditing = editingEntryID == entry.id
        let isExpanded = expandedIDs.contains(entry.id)
        let isLong = entry.text.count > 220

        return VStack(alignment: .leading, spacing: 10) {
            // Date row
            HStack(spacing: 8) {
                if entry.isToday {
                    Label("Today", systemImage: "circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(appTheme.accentColor)
                        .labelStyle(DateLabelStyle())
                } else {
                    Text(formattedDate(entry.date))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if isEditing {
                    Button("Cancel") {
                        hapticsManager.lightTap()
                        cancelEditing()
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cancel editing reflection")

                    Button("Save") {
                        hapticsManager.lightTap()
                        saveEditing(for: entry)
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(appTheme.accentColor)
                    .buttonStyle(.plain)
                    .disabled(editingDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityLabel("Save reflection changes")
                } else {
                    Button {
                        hapticsManager.lightTap()
                        beginEditing(entry)
                    } label: {
                        Image(systemName: "pencil")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Edit reflection")

                    Button {
                        hapticsManager.lightTap()
                        entryToDelete = entry
                        showDeleteConfirm = true
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Delete reflection")
                }
            }

            if isEditing {
                ScribbleTextEditor(text: $editingDraft)
                    .frame(minHeight: 120)
                    .padding(8)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(borderColor, lineWidth: 1)
                    }
            } else {
                // Reflection text
                Text(entry.text)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(isExpanded ? nil : (isLong ? 5 : nil))
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Show more / less
            if isLong && !isEditing {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        if isExpanded {
                            expandedIDs.remove(entry.id)
                        } else {
                            expandedIDs.insert(entry.id)
                        }
                    }
                } label: {
                    Text(isExpanded ? "Show less" : "Show more")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(appTheme.accentColor)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            entry.isToday
                ? appTheme.accentColor.opacity(0.07)
                : cardColor
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(
                    entry.isToday ? appTheme.accentColor.opacity(0.35) : borderColor,
                    lineWidth: entry.isToday ? 1.5 : 1
                )
        }
    }

    // MARK: - Helpers

    private func formattedDate(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInYesterday(date) { return "Yesterday" }

        let components = calendar.dateComponents([.day], from: date, to: Date())
        if let days = components.day, days < 7 {
            let f = DateFormatter()
            f.dateFormat = "EEEE"   // "Monday"
            return f.string(from: date)
        }

        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f.string(from: date)
    }

    private func beginEditing(_ entry: ReflectionEntry) {
        editingEntryID = entry.id
        editingDraft = entry.text
    }

    private func cancelEditing() {
        editingEntryID = nil
        editingDraft = ""
    }

    private func saveEditing(for entry: ReflectionEntry) {
        let trimmed = editingDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        reflectionStore.save(text: trimmed, dateKey: entry.id)
        cancelEditing()
    }
}

// Compact label style that hides the icon's default spacing
private struct DateLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon
                .font(.system(size: 6))
            configuration.title
        }
    }
}
