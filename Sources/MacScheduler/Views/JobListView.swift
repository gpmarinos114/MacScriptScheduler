import SwiftUI

struct JobListView: View {
    @EnvironmentObject var store: JobStore
    @Binding var selectedJobID: UUID?

    var body: some View {
        List(store.jobs, selection: $selectedJobID) { job in
            JobRowView(job: job)
                .tag(job.id)
        }
        .listStyle(.sidebar)
        .navigationTitle("Script Scheduler")
        .overlay {
            if store.jobs.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("No scheduled scripts")
                        .foregroundStyle(.secondary)
                    Text("Press + to add one")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }
}

struct JobRowView: View {
    let job: Job

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(job.enabled ? Color.green : Color.gray)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 2) {
                Text(job.name)
                    .fontWeight(.medium)
                    .lineLimit(1)
                Text(job.schedule.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}
