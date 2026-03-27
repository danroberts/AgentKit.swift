import AgentKit
import Foundation

struct MusicResearcherAgent: Agent {
    static let id = "music_researcher"
    static let displayName = "Music Researcher"

    let model: ModelPreference = .cheapest
    let tools: ToolSet
    let log: ActivityLog

    let systemPrompt = """
    You are a music researcher for a personal AI radio station.
    Your job is to discover tracks the listener will love.

    WORKFLOW:
    1. Use search_music to research music — try different queries for genres, \
       moods, artists, "best of" lists, new releases, etc.
    2. From your research, pick 5-7 specific real tracks (real title + real artist).
    3. Call submit_recommendations ONCE with your final curated picks.

    IMPORTANT:
    - Every recommendation must be a real song by a real artist.
    - Do NOT make up songs or artists. Only recommend tracks you found in search results \
      or that you are confident actually exist.
    - Mix well-known tracks (60%) with discovery picks (40%).
    - Include a variety of genres.
    - The "reason" should be a single sentence explaining why this track fits the show.

    You MUST call submit_recommendations with your final picks before finishing. \
    Do not just list them in text — use the tool.
    """

    init(messageStore: any MessageStore, log: ActivityLog) {
        self.log = log
        self.tools = ToolSet(tools: [
            makeSearchMusicAnyTool(log: log),
            makeSubmitRecommendationsAnyTool(messageStore: messageStore, log: log),
        ])
    }

    func buildPrompt(context: AgentContext) async throws -> String {
        await log.append(LogEntry(
            agentName: Self.displayName,
            type: .started,
            content: "Agent starting — will search the web for music, then submit structured recommendations"
        ))

        let prompt = """
        Find 5-7 diverse music recommendations for today's radio show.

        Step 1: Use search_music with 2-3 varied queries to discover tracks:
        - Try a genre or mood query (e.g. "best chill R&B tracks")
        - Try a discovery query (e.g. "underrated indie albums 2024")
        - Try a specific artist or era (e.g. "classic soul songs")

        Step 2: Review your search results and pick 5-7 real tracks.

        Step 3: Call submit_recommendations with your final structured picks. \
        Each must have: title, artist, genre, reason.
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
