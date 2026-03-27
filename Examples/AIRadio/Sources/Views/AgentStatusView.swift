import SwiftUI

struct AgentStatusView: View {
    let statuses: [String: AgentStatus]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Agents")
                .font(.headline)
                .padding(.bottom, 4)

            ForEach(RadioViewModel.agentOrder, id: \.self) { name in
                let status = statuses[name] ?? .idle
                HStack(spacing: 8) {
                    statusIcon(status)
                    Text(name)
                        .font(.system(.body, design: .monospaced))
                    Spacer()
                    statusLabel(status)
                }
            }
        }
        .padding()
    }

    @ViewBuilder
    private func statusIcon(_ status: AgentStatus) -> some View {
        switch status {
        case .idle:
            Circle()
                .fill(.gray.opacity(0.4))
                .frame(width: 10, height: 10)
        case .running:
            ProgressView()
                .controlSize(.small)
                .frame(width: 10, height: 10)
        case .completed:
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.caption)
        case .failed:
            Image(systemName: "xmark.circle.fill")
                .foregroundStyle(.red)
                .font(.caption)
        }
    }

    @ViewBuilder
    private func statusLabel(_ status: AgentStatus) -> some View {
        switch status {
        case .idle:
            Text("Idle")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .running:
            Text("Running")
                .font(.caption)
                .foregroundStyle(.yellow)
        case .completed:
            Text("Done")
                .font(.caption)
                .foregroundStyle(.green)
        case .failed(let msg):
            Text(msg)
                .font(.caption)
                .foregroundStyle(.red)
                .lineLimit(1)
        }
    }
}
