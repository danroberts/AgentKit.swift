import SwiftUI

struct MetricsView: View {
    let metrics: PipelineMetricsData?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Pipeline Metrics")
                .font(.headline)

            if let metrics {
                Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 6) {
                    GridRow {
                        metricCard(title: "Input Tokens", value: "\(metrics.totalInputTokens)")
                        metricCard(title: "Output Tokens", value: "\(metrics.totalOutputTokens)")
                        metricCard(title: "Cached Tokens", value: "\(metrics.totalCachedTokens)")
                    }
                    GridRow {
                        metricCard(title: "Total Steps", value: "\(metrics.stepCount)")
                        metricCard(title: "Latency", value: String(format: "%.1fs", metrics.totalLatency))
                        metricCard(title: "Est. Cost", value: formatCost(metrics.estimatedCost))
                    }
                }

                if !metrics.perAgentSteps.isEmpty {
                    Divider()
                    Text("Steps by Model")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    ForEach(Array(metrics.perAgentSteps.sorted(by: { $0.key < $1.key })), id: \.key) { model, steps in
                        HStack {
                            Text(model.isEmpty ? "unknown" : model)
                                .font(.system(.caption, design: .monospaced))
                            Spacer()
                            Text("\(steps) steps")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } else {
                Text("Run a show to see metrics.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
    }

    private func metricCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.title3, design: .monospaced, weight: .semibold))
        }
        .frame(minWidth: 100, alignment: .leading)
    }

    private func formatCost(_ cost: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 4
        return formatter.string(from: cost as NSDecimalNumber) ?? "$0.00"
    }
}
