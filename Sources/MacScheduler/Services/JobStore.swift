import Foundation
import Combine

@MainActor
final class JobStore: ObservableObject {

    @Published var jobs: [Job] = []
    @Published var lastError: String?

    private let saveURL: URL = {
        let support = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/MacScheduler")
        try? FileManager.default.createDirectory(at: support,
                                                  withIntermediateDirectories: true)
        return support.appendingPathComponent("jobs.json")
    }()

    init() { load() }

    // MARK: - CRUD

    func add(job: Job) {
        var j = job
        if j.name.isEmpty { j.name = j.scriptFileName }
        jobs.append(j)
        save()
        applyLaunchd(j)
    }

    func update(job: Job) {
        guard let idx = jobs.firstIndex(where: { $0.id == job.id }) else { return }
        let old = jobs[idx]
        // Uninstall old plist if it exists
        LaunchdService.shared.uninstall(job: old)
        jobs[idx] = job
        save()
        applyLaunchd(job)
    }

    func delete(job: Job) {
        LaunchdService.shared.uninstall(job: job)
        jobs.removeAll { $0.id == job.id }
        save()
    }

    func toggleEnabled(job: Job) {
        guard let idx = jobs.firstIndex(where: { $0.id == job.id }) else { return }
        jobs[idx].enabled.toggle()
        let updated = jobs[idx]
        save()
        do {
            if updated.enabled {
                try LaunchdService.shared.enable(job: updated)
            } else {
                LaunchdService.shared.disable(job: updated)
            }
        } catch {
            lastError = error.localizedDescription
        }
    }

    func runNow(job: Job) {
        do {
            try LaunchdService.shared.runNow(job: job)
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Imports an externally-discovered launchd job.
    /// Removes the original plist so there's no duplicate scheduling.
    func addImported(job: Job, existingPlistPath: String) {
        var j = job
        if j.name.isEmpty { j.name = j.scriptFileName }
        // Unload + remove the original external plist first
        let bootout = Process()
        bootout.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        // Derive the original label from the plist filename
        let originalLabel = URL(fileURLWithPath: existingPlistPath)
            .deletingPathExtension().lastPathComponent
        bootout.arguments = ["bootout", "gui/\(getuid())", existingPlistPath]
        try? bootout.run(); bootout.waitUntilExit()
        try? FileManager.default.removeItem(atPath: existingPlistPath)
        _ = originalLabel // silence unused warning
        jobs.append(j)
        save()
        applyLaunchd(j)
    }

    // MARK: - Persistence

    private func save() {
        do {
            let data = try JSONEncoder().encode(jobs)
            try data.write(to: saveURL)
        } catch {
            lastError = "Save failed: \(error.localizedDescription)"
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: saveURL) else { return }
        do {
            jobs = try JSONDecoder().decode([Job].self, from: data)
        } catch {
            lastError = "Load failed: \(error.localizedDescription)"
        }
    }

    private func applyLaunchd(_ job: Job) {
        do {
            try LaunchdService.shared.install(job: job)
        } catch {
            lastError = error.localizedDescription
        }
    }
}
