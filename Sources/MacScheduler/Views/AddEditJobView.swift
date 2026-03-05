import SwiftUI
import AppKit

enum JobFormMode {
    case add
    case edit(Job)
}

struct AddEditJobView: View {
    let mode: JobFormMode
    @EnvironmentObject var store: JobStore
    @Environment(\.dismiss) private var dismiss

    @State private var name         = ""
    @State private var scriptPath   = ""
    @State private var pythonPath   = "/usr/bin/python3"
    @State private var additionalArgs = ""
    @State private var notes        = ""
    @State private var schedule     = Schedule()
    @State private var enabled      = true

    @State private var validationError: String?

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    var body: some View {
        VStack(spacing: 0) {
            // Title bar
            HStack {
                Text(isEditing ? "Edit Scheduled Script" : "Add Scheduled Script")
                    .font(.headline)
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {

                    // Basic info
                    FormSection(title: "Script") {
                        LabeledInput(label: "Name") {
                            TextField("e.g. Daily Backup", text: $name)
                                .textFieldStyle(.roundedBorder)
                        }

                        LabeledInput(label: "Script Path") {
                            HStack {
                                TextField("/path/to/script.py", text: $scriptPath)
                                    .textFieldStyle(.roundedBorder)
                                Button("Browse…") { browseForScript() }
                            }
                        }

                        LabeledInput(label: "Python") {
                            HStack {
                                TextField("/usr/bin/python3", text: $pythonPath)
                                    .textFieldStyle(.roundedBorder)
                                Button("Browse…") { browseForPython() }
                            }
                        }

                        LabeledInput(label: "Arguments") {
                            TextField("--arg1 value1 --arg2 value2", text: $additionalArgs)
                                .textFieldStyle(.roundedBorder)
                        }

                        LabeledInput(label: "Notes") {
                            TextField("Optional description", text: $notes)
                                .textFieldStyle(.roundedBorder)
                        }
                    }

                    // Schedule
                    FormSection(title: "Schedule") {
                        ScheduleEditorView(schedule: $schedule)
                    }

                    // Enabled toggle
                    FormSection(title: "Status") {
                        Toggle("Enable this job immediately", isOn: $enabled)
                    }
                }
                .padding(24)
            }

            Divider()

            // Bottom buttons
            HStack {
                if let err = validationError {
                    Label(err, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.escape)
                Button(isEditing ? "Save Changes" : "Add Job") { submit() }
                    .keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .frame(minWidth: 560, idealWidth: 600, minHeight: 520)
        .onAppear {
            if case .edit(let job) = mode {
                name           = job.name
                scriptPath     = job.scriptPath
                pythonPath     = job.pythonPath
                additionalArgs = job.additionalArgs
                notes          = job.notes
                schedule       = job.schedule
                enabled        = job.enabled
            }
        }
    }

    // MARK: - Actions

    private func submit() {
        // Validate
        guard !scriptPath.trimmingCharacters(in: .whitespaces).isEmpty else {
            validationError = "Script path is required."
            return
        }
        validationError = nil

        let finalName = name.trimmingCharacters(in: .whitespaces).isEmpty
            ? URL(fileURLWithPath: scriptPath).lastPathComponent
            : name

        if case .edit(let existing) = mode {
            var updated = existing
            updated.name           = finalName
            updated.scriptPath     = scriptPath
            updated.pythonPath     = pythonPath
            updated.additionalArgs = additionalArgs
            updated.notes          = notes
            updated.schedule       = schedule
            updated.enabled        = enabled
            store.update(job: updated)
        } else {
            let job = Job(
                name: finalName,
                scriptPath: scriptPath,
                pythonPath: pythonPath,
                additionalArgs: additionalArgs,
                schedule: schedule,
                enabled: enabled,
                notes: notes
            )
            store.add(job: job)
        }
        dismiss()
    }

    private func browseForScript() {
        let panel = NSOpenPanel()
        panel.title = "Select Python Script"
        panel.allowedContentTypes = [.init(filenameExtension: "py")!]
        panel.allowsOtherFileTypes = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            scriptPath = url.path
            if name.isEmpty { name = url.deletingPathExtension().lastPathComponent }
        }
    }

    private func browseForPython() {
        let panel = NSOpenPanel()
        panel.title = "Select Python Interpreter"
        panel.allowsOtherFileTypes = true
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/usr/bin")
        if panel.runModal() == .OK, let url = panel.url {
            pythonPath = url.path
        }
    }
}

// MARK: - Schedule Editor

struct ScheduleEditorView: View {
    @Binding var schedule: Schedule

    private let weekdays = ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {

            // Type picker
            LabeledInput(label: "Run") {
                Picker("", selection: $schedule.type) {
                    ForEach(ScheduleType.allCases) { t in
                        Text(t.rawValue).tag(t)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }

            // Interval controls
            if schedule.type.supportsInterval {
                LabeledInput(label: "Every") {
                    HStack {
                        TextField("1", value: $schedule.intervalValue, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 72)
                        Text(unitLabel)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // Calendar controls
            if !schedule.type.supportsInterval {
                LabeledInput(label: "Time") {
                    HStack(spacing: 6) {
                        Picker("", selection: $schedule.hour) {
                            ForEach(0..<24) { h in
                                Text(String(format: "%02d", h)).tag(h)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(width: 64)
                        Text(":")
                        Picker("", selection: $schedule.minute) {
                            ForEach([0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55], id: \.self) { m in
                                Text(String(format: "%02d", m)).tag(m)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(width: 64)
                    }
                }

                if schedule.type == .weeklyAtTime {
                    LabeledInput(label: "Day") {
                        Picker("", selection: Binding(
                            get: { schedule.weekday ?? 1 },
                            set: { schedule.weekday = $0 }
                        )) {
                            ForEach(0..<7) { i in
                                Text(weekdays[i]).tag(i)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(width: 130)
                    }
                }

                if schedule.type == .monthlyAtTime {
                    LabeledInput(label: "Day of Month") {
                        Picker("", selection: Binding(
                            get: { schedule.day ?? 1 },
                            set: { schedule.day = $0 }
                        )) {
                            ForEach(1...31, id: \.self) { d in
                                Text("\(d)").tag(d)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(width: 80)
                    }
                }
            }

            // Preview
            HStack(spacing: 6) {
                Image(systemName: "info.circle")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                Text(schedule.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 4)
        }
    }

    private var unitLabel: String {
        switch schedule.type {
        case .everyNMinutes: return schedule.intervalValue == 1 ? "minute" : "minutes"
        case .everyNHours:   return schedule.intervalValue == 1 ? "hour" : "hours"
        case .everyNDays:    return schedule.intervalValue == 1 ? "day" : "days"
        default: return ""
        }
    }
}

// MARK: - Form Helpers

struct FormSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
            content()
        }
    }
}

struct LabeledInput<Content: View>: View {
    let label: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(label + ":")
                .foregroundStyle(.secondary)
                .frame(width: 110, alignment: .trailing)
                .padding(.trailing, 10)
            content()
        }
    }
}
