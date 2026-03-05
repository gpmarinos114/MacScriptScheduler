import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: JobStore
    @State private var selectedJobID: UUID?
    @State private var showingAddSheet    = false
    @State private var showingImportSheet = false

    var selectedJob: Job? {
        store.jobs.first { $0.id == selectedJobID }
    }

    var body: some View {
        NavigationSplitView {
            JobListView(selectedJobID: $selectedJobID)
                .navigationSplitViewColumnWidth(min: 240, ideal: 280)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            showingAddSheet = true
                        } label: {
                            Label("Add Job", systemImage: "plus")
                        }
                        .help("Add a new scheduled script")
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            showingImportSheet = true
                        } label: {
                            Label("Import Existing", systemImage: "arrow.down.doc")
                        }
                        .help("Discover and import launchd jobs created outside this app")
                    }
                }
        } detail: {
            if let job = selectedJob {
                JobDetailView(job: job, selectedJobID: $selectedJobID)
            } else {
                EmptyStateView()
            }
        }
        .sheet(isPresented: $showingAddSheet) {
            AddEditJobView(mode: .add)
        }
        .sheet(isPresented: $showingImportSheet) {
            ImportJobsView()
        }
        .alert("Error", isPresented: Binding(
            get: { store.lastError != nil },
            set: { if !$0 { store.lastError = nil } }
        )) {
            Button("OK", role: .cancel) { store.lastError = nil }
        } message: {
            Text(store.lastError ?? "")
        }
    }
}

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "clock.badge.checkmark")
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 64)
                .foregroundStyle(.secondary)
            Text("No Job Selected")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("Select a job from the sidebar or add a new one.")
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
