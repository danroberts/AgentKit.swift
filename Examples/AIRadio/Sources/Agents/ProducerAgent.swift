import AgentKit
import Foundation

struct ProducerAgent: Agent {
    static let id = "producer"
    static let displayName = "Show Producer"

    let model: ModelPreference = .balanced
    let log: ActivityLog

    let systemPrompt = """
    You are a radio show producer. Your job is to assemble a show plan from \
    available music recommendations and news stories.

    Rules:
    - Start with an intro segment (type: intro)
    - Include 4-6 music segments
    - Include 1 news block in the first half
    - Add 2-3 banter/transition segments between songs
    - End with an outro segment (type: outro)
    - Never play 2 music segments back-to-back without a banter transition
    - Total show should be approximately 30 minutes

    Output your show plan as a structured list of segments, each with:
    - type: intro, music, news, banter, or outro
    - title: segment title
    - content: what happens in this segment
    - durationSeconds: estimated duration
    """

    init(log: ActivityLog) {
        self.log = log
    }

    func buildPrompt(context: AgentContext) async throws -> String {
        await log.append(LogEntry(
            agentName: Self.displayName,
            type: .started,
            content: "Agent starting — reading research results from message store"
        ))

        let musicRecs = try await context.messages(MusicRecommendation.self, where: .all, limit: 15)
        let newsItems = try await context.messages(NewsHeadline.self, where: .all, limit: 10)

        await log.append(LogEntry(
            agentName: Self.displayName,
            type: .info,
            content: "Found \(musicRecs.count) music recs, \(newsItems.count) news items from message store",
            detail: "Music recommendations:\n"
                + musicRecs.map { "  - \"\($0.title)\" by \($0.artist) [\($0.genre)]" }.joined(separator: "\n")
                + "\n\nNews headlines:\n"
                + newsItems.map { "  - [\($0.category)] \($0.headline) (\($0.source))" }.joined(separator: "\n")
        ))

        let musicList = musicRecs.map { "- \"\($0.title)\" by \($0.artist) [\($0.genre)] — \($0.reason)" }
            .joined(separator: "\n")

        let newsList = newsItems.map { "- [\($0.category)] \($0.headline) (\($0.source)): \($0.summary)" }
            .joined(separator: "\n")

        let prompt = """
        Current time: \(Date.now.formatted())

        AVAILABLE MUSIC (\(musicRecs.count) tracks):
        \(musicList.isEmpty ? "No music recommendations available. Use placeholder tracks." : musicList)

        AVAILABLE NEWS (\(newsItems.count) stories):
        \(newsList.isEmpty ? "No news available. Skip the news segment." : newsList)

        Assemble a ~30-minute show plan with intro, music, banter, news, and outro segments.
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
