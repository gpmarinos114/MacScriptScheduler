import SwiftUI

struct LogView: View {
    let job: Job
    @EnvironmentObject var store: JobStore
    @Environment(\.dismiss) private var dismiss

    @State private var logText: String = ""
    @State private var showClearAlert = false
    @State private var refreshTimer: Timer?

    var body: some View {
        VStack(spacing: 0) {
            // Title bar
            HStack {
                Image(systemName: "doc.text")
                    .foregroundStyle(.secondary)
                Text("Logs — \(job.name)")
                    .font(.headline)
                Spacer()
                Button {
                    showClearAlert = true
                } label: {
                    Label("Clear", systemImage: "trash")
                }
                .help("Clear all log output")
                Button("Done") { dismiss() }
                    .keyboardShortcut(.escape)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            Divider()

            // Log paths info
            VStack(alignment: .leading, spacing: 4) {
                LogPathRow(label: "stdout", path: job.logPath)
                LogPathRow(label: "stderr", path: job.errorLogPath)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(.background.secondary)

            Divider()

            // Log content
            ScrollViewReader { proxy in
                ScrollView {
                    Text(logText)
                        .font(.system(.body, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .id("logBottom")
                }
                .background(Color(nsColor: .textBackgroundColor))
                .onChange(of: logText) { _, _ in
                    withAnimation { proxy.scrollTo("logBottom", anchor: .bottom) }
                }
            }

            Divider()

            // Footer
            HStack {
                Image(systemName: "arrow.clockwise")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                Text("Auto-refreshes every 3s")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("Refresh Now") { refreshLog() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .frame(minWidth: 700, idealWidth: 800, minHeight: 500, idealHeight: 600)
        .onAppear {
            refreshLog()
            refreshTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { _ in
                refreshLog()
            }
        }
        .onDisappear {
            refreshTimer?.invalidate()
            refreshTimer = nil
        }
        .alert("Clear Logs?", isPresented: $showClearAlert) {
            Button("Clear", role: .destructive) {
                LaunchdService.shared.clearLogs(for: job)
                refreshLog()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will erase all stdout and stderr log files for \"\(job.name)\".")
        }
    }

    private func refreshLog() {
        logText = LaunchdService.shared.logContents(for: job)
    }
}

struct LogPathRow: View {
    let label: String
    let path: String

    var body: some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .frame(width: 42, alignment: .trailing)
            Text(path)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}
