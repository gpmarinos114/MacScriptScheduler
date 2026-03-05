import SwiftUI

struct JobDetailView: View {
    let job: Job
    @Binding var selectedJobID: UUID?
    @EnvironmentObject var store: JobStore

    @State private var showingEditSheet   = false
    @State private var showingLogView     = false
    @State private var showingDeleteAlert = false
    @State private var runFeedback: String?
    @State private var liveLogPreview: String = ""
    @State private var logRefreshTimer: Timer?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                // Header
                headerSection

                Divider()

                // Details grid
                detailsSection

                Divider()

                // Actions
                actionsSection

                Divider()

                // Log preview
                logPreviewSection
            }
            .padding(32)
        }
        .navigationTitle(job.name)
        .navigationSubtitle(job.schedule.summary)
        .onAppear {
            refreshLogPreview()
            logRefreshTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
                refreshLogPreview()
            }
        }
        .onDisappear {
            logRefreshTimer?.invalidate()
            logRefreshTimer = nil
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Toggle(isOn: Binding(
                    get: { job.enabled },
                    set: { _ in store.toggleEnabled(job: job) }
                )) {
                    Label(
                        job.enabled ? "Enabled" : "Disabled",
                        systemImage: job.enabled ? "pause.circle" : "play.circle"
                    )
                }
                .toggleStyle(.button)
                .help(job.enabled ? "Disable this job" : "Enable this job")

                Button {
                    showingEditSheet = true
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                .help("Edit this job")

                Button(role: .destructive) {
                    showingDeleteAlert = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .help("Delete this job")
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            AddEditJobView(mode: .edit(job))
        }
        .sheet(isPresented: $showingLogView) {
            LogView(job: job)
        }
        .alert("Delete \"\(job.name)\"?", isPresented: $showingDeleteAlert) {
            Button("Delete", role: .destructive) {
                store.delete(job: job)
                selectedJobID = nil
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will remove the job and its launchd schedule. Logs will not be deleted.")
        }
    }

    // MARK: - Sections

    private var headerSection: some View {
        HStack(alignment: .top, spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(job.enabled ? Color.accentColor.opacity(0.15) : Color.secondary.opacity(0.10))
                    .frame(width: 56, height: 56)
                Image(systemName: "scroll")
                    .font(.title)
                    .foregroundStyle(job.enabled ? Color.accentColor : .secondary)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(job.name)
                    .font(.title2)
                    .fontWeight(.semibold)
                StatusBadge(enabled: job.enabled)
                if !job.notes.isEmpty {
                    Text(job.notes)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                }
            }
            Spacer()
        }
    }

    private var detailsSection: some View {
        Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 10) {
            InfoRow(label: "Script", value: job.scriptPath)
            InfoRow(label: "Python", value: job.pythonPath)
            InfoRow(label: "Schedule", value: job.schedule.summary)
            if !job.additionalArgs.isEmpty {
                InfoRow(label: "Arguments", value: job.additionalArgs)
            }
            InfoRow(label: "Created", value: job.createdAt.formatted(date: .abbreviated, time: .shortened))
            InfoRow(label: "Log File", value: job.logPath)
        }
    }

    private var actionsSection: some View {
        HStack(spacing: 12) {
            Button {
                runFeedback = nil
                store.runNow(job: job)
                runFeedback = "Script started"
            } label: {
                Label("Run Now", systemImage: "play.fill")
            }
            .buttonStyle(.borderedProminent)
            .help("Execute the script immediately")

            Button {
                showingLogView = true
            } label: {
                Label("View Logs", systemImage: "doc.text.magnifyingglass")
            }
            .buttonStyle(.bordered)

            if let feedback = runFeedback {
                Text(feedback)
                    .font(.caption)
                    .foregroundStyle(.green)
                    .transition(.opacity)
            }

            Spacer()
        }
    }

    private var logPreviewSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Recent Output")
                    .font(.headline)
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 6, height: 6)
                    Text("Live")
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundStyle(.green)
                }
                Spacer()
                Button("View Full Log") { showingLogView = true }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundColor(.accentColor)
            }
            Text(liveLogPreview.isEmpty ? "No output yet." : liveLogPreview)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.primary.opacity(0.8))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(.background.secondary)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .lineLimit(15)
                .truncationMode(.head)
        }
    }

    private func refreshLogPreview() {
        let log = LaunchdService.shared.logContents(for: job)
        liveLogPreview = String(log.suffix(600))
    }
}

// MARK: - Supporting views

struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        GridRow {
            Text(label)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .gridColumnAlignment(.trailing)
            Text(value)
                .textSelection(.enabled)
                .lineLimit(1)
                .truncationMode(.middle)
                .gridColumnAlignment(.leading)
        }
    }
}

struct StatusBadge: View {
    let enabled: Bool

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(enabled ? Color.green : Color.gray).frame(width: 7, height: 7)
            Text(enabled ? "Active" : "Inactive")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(enabled ? .green : .secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            Capsule().fill(enabled ? Color.green.opacity(0.12) : Color.secondary.opacity(0.10))
        )
    }
}
