import Foundation

struct ExternalLaunchdJob: Identifiable {
    let id = UUID()
    let label: String
    let plistPath: String
    let programArguments: [String]
    let scheduleDescription: String
    let parsedSchedule: Schedule?

    // For import form
    var importedName: String
    var isPythonScript: Bool
    var detectedPythonPath: String
    var detectedScriptPath: String
    var detectedExtraArgs: String

    var programSummary: String {
        programArguments.first ?? "(no program)"
    }
}
