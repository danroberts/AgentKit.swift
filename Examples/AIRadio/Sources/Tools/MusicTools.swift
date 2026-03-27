import AgentKit
import Foundation

// MARK: - Research Tool (web search, returns raw results)

struct SearchMusicTool: Tool {
    static let name = "search_music"
    static let description = """
        Search the web for music tracks, artists, or albums. Returns web search \
        results you can use to research what to recommend. Use this to discover \
        tracks, then call submit_recommendations with your final curated picks.
        """

    let log: ActivityLog

    struct Input: ToolInput {
        let query: String
    }

    struct Output: ToolOutput {
        let results: [SearchResult]

        struct SearchResult: Codable, Sendable {
            let title: String
            let snippet: String
            let url: String
        }
    }

    func call(_ input: Input) async throws -> Output {
        await log.append(LogEntry(
            agentName: MusicResearcherAgent.displayName,
            type: .toolCall,
            content: "search_music(query=\"\(input.query)\")"
        ))

        let searchQuery = "\(input.query) music songs tracks"
        let webResults: [WebSearch.Result]
        do {
            webResults = try await WebSearch.search(query: searchQuery, maxResults: 8)
        } catch {
            await log.append(LogEntry(
                agentName: MusicResearcherAgent.displayName,
                type: .error,
                content: "search_music failed: \(error.localizedDescription)"
            ))
            throw error
        }

        let results = webResults.map { Output.SearchResult(
            title: $0.title,
            snippet: $0.snippet,
            url: $0.url
        )}

        await log.append(LogEntry(
            agentName: MusicResearcherAgent.displayName,
            type: .toolResult,
            content: "search_music -> \(results.count) web results",
            detail: results.enumerated().map { "\($0 + 1). \($1.title)\n   \($1.snippet)\n   \($1.url)" }
                .joined(separator: "\n")
        ))

        return Output(results: results)
    }
}

// MARK: - Structured Output Tool (publishes curated recommendations)

struct SubmitRecommendationsTool: Tool {
    static let name = "submit_recommendations"
    static let description = """
        Submit your final curated music recommendations for the radio show. \
        Call this ONCE after you've finished researching with search_music. \
        Each recommendation must have a real track title and real artist name.
        """

    let messageStore: any MessageStore
    let log: ActivityLog

    struct Input: ToolInput {
        let recommendations: [Recommendation]

        struct Recommendation: Codable, Sendable {
            let title: String
            let artist: String
            let genre: String
            let reason: String
        }
    }

    struct Output: ToolOutput {
        let accepted: Int
    }

    func call(_ input: Input) async throws -> Output {
        await log.append(LogEntry(
            agentName: MusicResearcherAgent.displayName,
            type: .toolCall,
            content: "submit_recommendations(\(input.recommendations.count) tracks)",
            detail: input.recommendations.enumerated()
                .map { "\($0 + 1). \"\($1.title)\" by \($1.artist) [\($1.genre)] — \($1.reason)" }
                .joined(separator: "\n")
        ))

        for rec in input.recommendations {
            try await messageStore.publish(MusicRecommendation(
                title: rec.title,
                artist: rec.artist,
                genre: rec.genre,
                reason: rec.reason
            ))
        }

        await log.append(LogEntry(
            agentName: MusicResearcherAgent.displayName,
            type: .toolResult,
            content: "submit_recommendations -> \(input.recommendations.count) published to message store"
        ))

        return Output(accepted: input.recommendations.count)
    }
}

// MARK: - AnyTool Factories

func makeSearchMusicAnyTool(log: ActivityLog) -> AnyTool {
    AnyTool(
        SearchMusicTool(log: log),
        inputSchema: .object(
            properties: [
                "query": .string(description: "Search query for music — artist names, genres, moods, or specific songs"),
            ],
            required: ["query"],
            description: nil
        )
    )
}

func makeSubmitRecommendationsAnyTool(messageStore: any MessageStore, log: ActivityLog) -> AnyTool {
    AnyTool(
        SubmitRecommendationsTool(messageStore: messageStore, log: log),
        inputSchema: .object(
            properties: [
                "recommendations": .array(
                    items: .object(
                        properties: [
                            "title": .string(description: "The track title (must be a real song)"),
                            "artist": .string(description: "The artist name (must be a real artist)"),
                            "genre": .string(description: "Genre or style tag (e.g. indie rock, R&B, electronic)"),
                            "reason": .string(description: "One sentence on why this track fits the show"),
                        ],
                        required: ["title", "artist", "genre", "reason"],
                        description: nil
                    ),
                    description: "Array of 5-7 music recommendations"
                ),
            ],
            required: ["recommendations"],
            description: nil
        )
    )
}
