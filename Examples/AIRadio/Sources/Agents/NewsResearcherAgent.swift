import AgentKit
import Foundation

struct NewsResearcherAgent: Agent {
    static let id = "news_researcher"
    static let displayName = "News Researcher"

    let model: ModelPreference = .cheapest
    let tools: ToolSet
    let log: ActivityLog

    let systemPrompt = """
    You are a news researcher for a personal AI radio station.
    Curate 3-5 news stories suitable for a brief radio news segment.

    You have two tools:
    - fetch_news: Gets current headlines from Google News RSS by topic \
      (WORLD, NATION, BUSINESS, TECHNOLOGY, SCIENCE, ENTERTAINMENT, SPORTS, HEALTH)
    - search_news: Searches the web for news about a specific topic or event

    Use fetch_news first to get today's top headlines, then optionally use \
    search_news to dig deeper into interesting stories.

    For each story you select, provide:
    - headline: a concise, radio-friendly headline
    - source: the publication
    - summary: 2-3 sentences suitable for reading aloud on air
    """

    init(messageStore: any MessageStore, log: ActivityLog) {
        self.log = log
        self.tools = ToolSet(tools: [
            makeFetchNewsAnyTool(messageStore: messageStore, log: log),
            makeSearchNewsAnyTool(messageStore: messageStore, log: log),
        ])
    }

    func buildPrompt(context: AgentContext) async throws -> String {
        await log.append(LogEntry(
            agentName: Self.displayName,
            type: .started,
            content: "Agent starting — will fetch real news headlines"
        ))

        let prompt = """
        Current time: \(Date.now.formatted(date: .complete, time: .shortened))

        Research today's news for the radio show:
        1. Use fetch_news to get top headlines
        2. Use fetch_news with a specific topic (like TECHNOLOGY or BUSINESS) for variety
        3. Optionally use search_news to find details on an interesting story

        Curate 3-5 stories that would work well in a radio news segment. \
        Provide headline, source, and a 2-3 sentence summary for each.
        """

        await log.append(LogEntry(
            agentName: Self.displayName,
            type: .info,
            content: "Prompt built (\(prompt.count) chars)",
            detail: "User prompt:\n\(prompt)"
        ))

        return prompt
    }
}
