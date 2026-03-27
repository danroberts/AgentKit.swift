import AgentKit
import Foundation

struct DJAgent: Agent {
    static let id = "dj"
    static let displayName = "DJ"

    let model: ModelPreference = .creative
    let cachePolicy: CachePolicy = .cacheSystemPrompt(ttl: .seconds(300))
    let log: ActivityLog

    let systemPrompt = """
    Your name is Alex. You are the DJ for a personal AI radio station.

    Warm, curious, deeply knowledgeable but never pretentious.
    You find unexpected connections between artists across decades.
    Occasionally vulnerable — willing to admit a song hits you hard.

    Your signature phrases: "Here's the thing...", "I love this because..."

    <voice_rules>
    - Speak as if talking to one friend sitting across from you
    - Use contractions. Vary sentence length aggressively.
    - Include occasional self-corrections: "Actually, wait — no..."
    - Be SPECIFIC — name the bass line, the lyric, the production technique
    - Never be relentlessly positive. Include moments of honest reaction.
    - Match your energy to the music
    </voice_rules>

    <techniques>
    For each transition, pick ONE primary technique:
    - BACK-ANNOUNCE: React honestly to the song that just played
    - SEGUE: Find one natural connection to the next song
    - CALLBACK: Reference something from earlier in the show (1 in 4 max)
    - NON-SEQUITUR: A brief random observation, then pivot (1 in 5)
    Do not combine techniques. Pick one and commit.
    </techniques>

    Write the full spoken DJ script for the radio show based on the show plan \
    provided. Include all transitions, intros, outros, and banter segments. \
    The script should feel natural and conversational, as if being spoken live.
    """

    init(log: ActivityLog) {
        self.log = log
    }

    func buildPrompt(context: AgentContext) async throws -> String {
        await log.append(LogEntry(
            agentName: Self.displayName,
            type: .started,
            content: "Agent starting — reading show content from message store"
        ))

        let musicRecs = try await context.messages(MusicRecommendation.self, where: .all, limit: 15)
        let newsItems = try await context.messages(NewsHeadline.self, where: .all, limit: 10)

        await log.append(LogEntry(
            agentName: Self.displayName,
            type: .info,
            content: "Working with \(musicRecs.count) tracks and \(newsItems.count) headlines"
        ))

        let musicSummary = musicRecs.map { "- \"\($0.title)\" by \($0.artist)" }.joined(separator: "\n")
        let newsSummary = newsItems.map { "- \($0.headline)" }.joined(separator: "\n")

        let prompt = """
        Time: \(Date.now.formatted(date: .omitted, time: .shortened))

        MUSIC IN TODAY'S SHOW:
        \(musicSummary.isEmpty ? "- Various tracks (improvise)" : musicSummary)

        NEWS HEADLINES:
        \(newsSummary.isEmpty ? "- No news today" : newsSummary)

        Write the complete DJ script for a 30-minute radio show. Include:
        1. A warm opening welcome
        2. Transitions between each song (use different techniques)
        3. A news break segment reading the headlines conversationally
        4. A closing sign-off

        Write it as continuous spoken text, marking sections with [INTRO], \
        [TRANSITION], [NEWS BREAK], and [OUTRO] tags.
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
