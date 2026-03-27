import SwiftUI

struct LogView: View {
    let entries: [LogEntry]
    @Binding var selectedFilter: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header with filter
            HStack {
                Text("Activity Log")
                    .font(.headline)

                Spacer()

                Text("\(entries.count) events")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Picker("Filter", selection: $selectedFilter) {
                    Text("All").tag(String?.none)
                    Divider()
                    Text("Pipeline").tag(String?.some("Pipeline"))
                    Text("MessageStore").tag(String?.some("MessageStore"))
                    Text("LLM").tag(String?.some("LLM"))
                    Divider()
                    Text(MusicResearcherAgent.displayName).tag(String?.some(MusicResearcherAgent.displayName))
                    Text(NewsResearcherAgent.displayName).tag(String?.some(NewsResearcherAgent.displayName))
                    Text(ProducerAgent.displayName).tag(String?.some(ProducerAgent.displayName))
                    Text(DJAgent.displayName).tag(String?.some(DJAgent.displayName))
                }
                .pickerStyle(.menu)
                .frame(width: 180)
            }
            .padding(.horizontal)
            .padding(.top, 8)
            .padding(.bottom, 4)

            Divider()

            if entries.isEmpty {
                ContentUnavailableView {
                    Label("No Activity", systemImage: "text.alignleft")
                } description: {
                    Text("Start a show to see agent activity here.")
                }
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 1) {
                            ForEach(entries) { entry in
                                LogEntryRow(entry: entry)
                                    .id(entry.id)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                    }
                    .onChange(of: entries.count) {
                        if let last = entries.last {
                            withAnimation(.easeOut(duration: 0.2)) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Log Entry Row

private struct LogEntryRow: View {
    let entry: LogEntry
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Main row
            HStack(alignment: .top, spacing: 6) {
                // Expand button (only if detail exists)
                if entry.detail != nil {
                    Button(action: { isExpanded.toggle() }) {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 12, height: 12)
                    }
                    .buttonStyle(.plain)
                } else {
                    Color.clear.frame(width: 12, height: 12)
                }

                // Timestamp
                Text(entry.timestamp, format: .dateTime.hour().minute().second())
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .frame(width: 78, alignment: .leading)

                // Type badge
                typeBadge
                    .frame(width: 52)

                // Agent name
                Text(entry.agentName)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(agentColor)
                    .frame(width: 110, alignment: .leading)

                // Content
                Text(entry.content)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(contentColor)
                    .lineLimit(isExpanded ? nil : 2)
                    .textSelection(.enabled)
            }
            .padding(.vertical, 3)
            .padding(.horizontal, 4)
            .background(rowBackground)
            .contentShape(Rectangle())
            .onTapGesture {
                if entry.detail != nil {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        isExpanded.toggle()
                    }
                }
            }

            // Expanded detail
            if isExpanded, let detail = entry.detail {
                Text(detail)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .padding(.leading, 28)
                    .padding(.trailing, 8)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.03))
            }
        }
    }

    @ViewBuilder
    private var typeBadge: some View {
        let (label, color) = badgeInfo
        Text(label)
            .font(.system(size: 8, weight: .bold, design: .monospaced))
            .padding(.horizontal, 3)
            .padding(.vertical, 1)
            .background(color.opacity(0.15))
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 3))
    }

    private var badgeInfo: (String, Color) {
        switch entry.type {
        case .started: ("START", .blue)
        case .info: ("INFO", .secondary)
        case .llmRequest: ("LLM>", .cyan)
        case .llmResponse: ("LLM<", .indigo)
        case .toolCall: ("TOOL>", .orange)
        case .toolResult: ("TOOL<", .yellow)
        case .messagePublish: ("PUB", .mint)
        case .messageQuery: ("QRY", .teal)
        case .completed: ("DONE", .green)
        case .error: ("ERR", .red)
        }
    }

    private var agentColor: Color {
        switch entry.agentName {
        case MusicResearcherAgent.displayName: .blue
        case NewsResearcherAgent.displayName: .orange
        case ProducerAgent.displayName: .purple
        case DJAgent.displayName: .green
        case "Pipeline": .primary
        case "MessageStore": .teal
        case "LLM": .indigo
        default: .secondary
        }
    }

    private var contentColor: Color {
        switch entry.type {
        case .error: .red
        case .llmRequest, .llmResponse: .primary
        default: .primary
        }
    }

    private var rowBackground: Color {
        switch entry.type {
        case .error: Color.red.opacity(0.05)
        case .llmRequest: Color.cyan.opacity(0.03)
        case .llmResponse: Color.indigo.opacity(0.03)
        case .toolCall, .toolResult: Color.orange.opacity(0.03)
        case .messagePublish: Color.mint.opacity(0.03)
        default: .clear
        }
    }
}
