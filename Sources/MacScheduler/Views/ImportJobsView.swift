import SwiftUI

struct ImportJobsView: View {
    @EnvironmentObject var store: JobStore
    @Environment(\.dismiss) private var dismiss

    @State private var discovered:   [ExternalLaunchdJob] = []
    @State private var selected:     Set<UUID>            = []
    @State private var editedNames:  [UUID: String]       = [:]
    @State private var isScanning    = false
    @State private var importDone    = false

    private var managedLabels: Set<String> {
        Set(store.jobs.map { $0.launchdLabel })
    }

    var body: some View {
        VStack(spacing: 0) {

            // Title bar
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "arrow.down.doc")
                    .font(.title2)
                    .foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Import Existing launchd Jobs")
                        .font(.headline)
                    Text("Scans ~/Library/LaunchAgents for jobs not yet managed by this app.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button { scan() } label: {
                    Label("Rescan", systemImage: "arrow.clockwise")
                }
                .disabled(isScanning)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)

            Divider()

            // Content area
            if isScanning {
                Spacer()
                ProgressView("Scanning ~/Library/LaunchAgents…")
                    .frame(maxWidth: .infinity)
                Spacer()
            } else if discovered.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: "tray.full")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("No external launchd agents found")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Text("All jobs in ~/Library/LaunchAgents are already managed by this app,\nor none were found.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }
                .padding(40)
                Spacer()
            } else {
                // Selection header
                HStack {
                    Text("\(discovered.count) job\(discovered.count == 1 ? "" : "s") found")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(selected.count == discovered.count ? "Deselect All" : "Select All") {
                        if selected.count == discovered.count {
                            selected.removeAll()
                        } else {
                            selected = Set(discovered.map { $0.id })
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.subheadline)
                    .foregroundColor(.accentColor)
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 4)

                List(discovered) { job in
                    ExternalJobRow(
                        job: job,
                        isSelected: selected.contains(job.id),
                        editedName: Binding(
                            get: { editedNames[job.id] ?? job.importedName },
                            set: { editedNames[job.id] = $0 }
                        ),
                        onToggle: { toggleSelection(job) }
                    )
                }
                .listStyle(.inset)
            }

            Divider()

            // Footer
            if importDone {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("Imported successfully!")
                        .foregroundStyle(.green)
                    Spacer()
                    Button("Done") { dismiss() }
                        .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            } else {
                HStack {
                    if !selected.isEmpty {
                        Text("\(selected.count) selected")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Cancel") { dismiss() }
                        .keyboardShortcut(.escape)
                    Button("Import \(selected.isEmpty ? "" : "(\(selected.count))")") {
                        importSelected()
                    }
                    .keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(.borderedProminent)
                    .disabled(selected.isEmpty)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
        }
        .frame(minWidth: 680, idealWidth: 740, minHeight: 480, idealHeight: 560)
        .onAppear { scan() }
    }

    // MARK: - Actions

    private func scan() {
        isScanning = true
        importDone = false
        Task.detached {
            let jobs = LaunchdScanner.shared.discoverExternalJobs(excluding: await managedLabels)
            await MainActor.run {
                discovered = jobs
                // Pre-select all by default
                selected   = Set(jobs.map { $0.id })
                isScanning = false
            }
        }
    }

    private func toggleSelection(_ job: ExternalLaunchdJob) {
        if selected.contains(job.id) {
            selected.remove(job.id)
        } else {
            selected.insert(job.id)
        }
    }

    private func importSelected() {
        let toImport = discovered.filter { selected.contains($0.id) }
        for ext in toImport {
            let name = (editedNames[ext.id] ?? ext.importedName)
                .trimmingCharacters(in: .whitespaces)
                .isEmpty ? ext.label : (editedNames[ext.id] ?? ext.importedName)

            var job = Job(
                name:           name,
                scriptPath:     ext.detectedScriptPath,
                pythonPath:     ext.detectedPythonPath,
                additionalArgs: ext.detectedExtraArgs,
                schedule:       ext.parsedSchedule ?? Schedule(),
                enabled:        LaunchdService.shared.isLoaded(job: buildTempJob(from: ext, name: name)),
                notes:          "Imported from \(ext.label)"
            )

            // For non-Python jobs, store the full command in scriptPath
            if !ext.isPythonScript && job.scriptPath.isEmpty {
                job.scriptPath     = ext.programArguments.first ?? ""
                job.pythonPath     = ext.programArguments.first ?? ""
                job.additionalArgs = ext.programArguments.dropFirst().joined(separator: " ")
            }

            // If there's already a plist, don't re-install, just track it
            store.addImported(job: job, existingPlistPath: ext.plistPath)
        }
        importDone = true
    }

    private func buildTempJob(from ext: ExternalLaunchdJob, name: String) -> Job {
        Job(name: name, scriptPath: ext.detectedScriptPath)
    }
}

// MARK: - Row View

struct ExternalJobRow: View {
    let job: ExternalLaunchdJob
    let isSelected: Bool
    @Binding var editedName: String
    let onToggle: () -> Void

    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                // Checkbox
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    .onTapGesture { onToggle() }

                VStack(alignment: .leading, spacing: 4) {
                    // Name field
                    HStack {
                        TextField("Name", text: $editedName)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 260)
                        Spacer()
                        // Schedule badge
                        Text(job.scheduleDescription)
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                            .foregroundColor(.accentColor)
                    }

                    // Label & program
                    Text(job.label)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)

                    if job.isPythonScript {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.caption2)
                                .foregroundStyle(.green)
                            Text("Python script detected: \(URL(fileURLWithPath: job.detectedScriptPath).lastPathComponent)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        HStack(spacing: 4) {
                            Image(systemName: "terminal")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                            Text("Generic program: \(job.programSummary)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }

                Spacer()

                // Expand toggle
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() }
                } label: {
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .onTapGesture { onToggle() }

            // Expanded detail
            if expanded {
                VStack(alignment: .leading, spacing: 6) {
                    Divider().padding(.leading, 36)
                    VStack(alignment: .leading, spacing: 4) {
                        DetailLine(label: "Plist", value: job.plistPath)
                        DetailLine(label: "Command", value: job.programArguments.joined(separator: " "))
                        if !job.detectedExtraArgs.isEmpty {
                            DetailLine(label: "Extra Args", value: job.detectedExtraArgs)
                        }
                    }
                    .padding(.leading, 36)
                    .padding(.bottom, 8)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}

struct DetailLine: View {
    let label: String
    let value: String
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(label + ":")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .frame(width: 64, alignment: .trailing)
            Text(value)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.primary.opacity(0.7))
                .textSelection(.enabled)
                .lineLimit(2)
        }
    }
}
