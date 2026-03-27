import SwiftUI

struct ContentView: View {
    @Bindable var viewModel: RadioViewModel

    var body: some View {
        HSplitView {
            // Left sidebar
            VStack(alignment: .leading, spacing: 0) {
                // Header + controls
                VStack(alignment: .leading, spacing: 12) {
                    Text("AI Radio")
                        .font(.largeTitle.bold())

                    Text("Multi-agent pipeline demo built with swift-agents")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack {
                        Button(action: { viewModel.startShow() }) {
                            Label("Start Show", systemImage: "play.fill")
                        }
                        .disabled(viewModel.isRunning)
                        .buttonStyle(.borderedProminent)

                        Button(action: { viewModel.stopShow() }) {
                            Label("Stop", systemImage: "stop.fill")
                        }
                        .disabled(!viewModel.isRunning)
                        .buttonStyle(.bordered)
                    }

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .padding(8)
                            .background(.red.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }
                .padding()

                Divider()

                // Agent statuses
                AgentStatusView(statuses: viewModel.agentStatuses)

                Divider()

                // Metrics
                MetricsView(metrics: viewModel.pipelineMetrics)

                Spacer()
            }
            .frame(minWidth: 300, idealWidth: 320, maxWidth: 400)

            // Right panel
            VSplitView {
                // Activity log with filter
                LogView(
                    entries: viewModel.filteredLogEntries,
                    selectedFilter: $viewModel.selectedAgentFilter
                )
                .frame(minHeight: 300)

                // DJ Script output
                VStack(alignment: .leading, spacing: 0) {
                    Text("DJ Script Output")
                        .font(.headline)
                        .padding(.horizontal)
                        .padding(.top, 8)

                    if let script = viewModel.djScriptOutput {
                        ScrollView {
                            Text(script)
                                .font(.system(.body, design: .monospaced))
                                .textSelection(.enabled)
                                .padding()
                        }
                    } else {
                        ContentUnavailableView {
                            Label("No Script", systemImage: "mic")
                        } description: {
                            Text("The DJ script will appear here after the show runs.")
                        }
                    }
                }
                .frame(minHeight: 150)
            }
            .frame(minWidth: 600)
        }
        .frame(minWidth: 1000, minHeight: 700)
    }
}
