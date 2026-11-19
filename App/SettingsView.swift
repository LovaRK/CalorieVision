import SwiftUI
import UniformTypeIdentifiers
import CVDomain
import CVLogFeature

/// Privacy, data export and delete-all (ADR-017).
struct SettingsView: View {
    @Environment(MealStore.self) private var store
    @Environment(HealthKitSync.self) private var health
    @Environment(\.dismiss) private var dismiss

    @State private var exportURL: URL?
    @State private var exportError: String?
    @State private var confirmErase = false
    @State private var eraseError: String?
    @State private var erased = false
    @State private var choosingFile = false
    @State private var pendingImport: UserDataImportPlan?
    @State private var importMessage: String?
    @State private var importError: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Your meals, goals and favorites stay on this iPhone. Photos and labels are read on the "
                        + "phone and are never uploaded. CalorieVision has no account and makes no network requests.")
                        .font(.callout)
                } header: {
                    Text("Privacy")
                }

                Section {
                    Picker("Energy", selection: Binding(
                        get: { store.displayUnits.energy },
                        set: { store.setDisplayUnits(DisplayUnits(energy: $0, weight: store.displayUnits.weight)) }
                    )) {
                        ForEach(EnergyUnit.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    Picker("Food weight", selection: Binding(
                        get: { store.displayUnits.weight },
                        set: { store.setDisplayUnits(DisplayUnits(energy: store.displayUnits.energy, weight: $0)) }
                    )) {
                        ForEach(WeightUnit.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                } header: {
                    Text("Units")
                } footer: {
                    Text("Changes how amounts are shown. Goals are still entered in kcal and macros in grams; "
                        + "Siri and the widget show kcal.")
                }

                Section {
                    if let exportURL {
                        ShareLink(item: exportURL) {
                            Label("Share export file", systemImage: "square.and.arrow.up")
                        }
                    } else {
                        Button("Prepare export", systemImage: "doc.badge.arrow.up") { prepareExport() }
                    }
                    if let exportError {
                        Text(exportError).foregroundStyle(.red)
                    }
                    Button("Import from a file…", systemImage: "square.and.arrow.down") { choosingFile = true }
                        .disabled(!store.canImportData)
                    if let importMessage {
                        Text(importMessage).foregroundStyle(.secondary)
                    }
                    if let importError {
                        Text(importError).foregroundStyle(.red)
                    }
                } header: {
                    Text("Your data")
                } footer: {
                    Text("A JSON file with all logged meals (with the numbers saved at the time), templates, "
                        + "favorites and your goals. Anyone you share it with can read it.")
                }

                Section {
                    Button("Delete all my data", systemImage: "trash", role: .destructive) { confirmErase = true }
                        .disabled(!store.canEraseAllData)
                    if erased {
                        Text("All data was deleted.").foregroundStyle(.secondary)
                    }
                    if let eraseError {
                        Text(eraseError).foregroundStyle(.red)
                    }
                } footer: {
                    Text(store.canEraseAllData
                        ? "Deletes every meal, your own foods, barcodes, templates, favorites, remembered photo "
                            + "choices and goals from this iPhone. This cannot be undone. Entries already saved to "
                            + "Apple Health stay there; remove them in the Health app."
                        : "Your data isn't being saved on this device right now, so there is nothing to delete.")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Delete all your data?", isPresented: $confirmErase, titleVisibility: .visible) {
                Button("Delete everything", role: .destructive) { erase() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This cannot be undone.")
            }
            .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.json]) { result in
                preview(result)
            }
            .confirmationDialog(
                "Import this data?", isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } }),
                titleVisibility: .visible, presenting: pendingImport
            ) { plan in
                if !plan.isEmpty { Button("Import") { runImport(plan) } }
                Button("Cancel", role: .cancel) {}
            } message: { plan in
                Text(plan.summary)
            }
            .onDisappear { removeExportFile() }
        }
    }

    /// Reads the chosen file and shows what it would add; nothing is changed until the user confirms.
    private func preview(_ result: Result<URL, Error>) {
        importMessage = nil
        importError = nil
        let url: URL
        do { url = try result.get() } catch {
            importError = error.localizedDescription
            return
        }
        // Read and decode off the main actor, with the size limit applied before the file is loaded.
        Task {
            do {
                let export = try await Task.detached(priority: .userInitiated) { () throws -> UserDataExport in
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    return try UserDataExport.readImportFile(at: url)
                }.value
                pendingImport = try store.previewImport(export)
            } catch {
                importError = error.localizedDescription
            }
        }
    }

    private func runImport(_ plan: UserDataImportPlan) {
        do {
            try store.applyImport(plan)
            importMessage = "Imported. " + plan.summary.replacingOccurrences(of: "Will add", with: "Added")
        } catch {
            importError = "Nothing was imported: \(error.localizedDescription)"
        }
    }

    private func prepareExport() {
        exportError = nil
        do {
            let data = try store.exportData()
            let name = "CalorieVision-export-\(Date.now.formatted(.iso8601.year().month().day())).json"
            let url = URL.temporaryDirectory.appending(path: name, directoryHint: .notDirectory)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            exportURL = url
        } catch {
            exportError = "The export could not be created: \(error.localizedDescription)"
        }
    }

    /// The export file holds all meals; do not leave it in the temporary folder.
    private func removeExportFile() {
        if let exportURL { try? FileManager.default.removeItem(at: exportURL) }
        exportURL = nil
    }

    private func erase() {
        eraseError = nil
        do {
            try store.eraseAllData()
            health.resetAfterErase()
            removeExportFile()
            erased = true
        } catch {
            eraseError = "Nothing was deleted: \(error.localizedDescription)"
        }
    }
}
