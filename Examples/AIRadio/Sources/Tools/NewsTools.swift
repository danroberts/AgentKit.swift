import AgentKit
import Foundation

struct FetchNewsTool: Tool {
    static let name = "fetch_news"
    static let description = """
        Fetch current news headlines from Google News RSS feeds. Returns real, \
        up-to-date headlines. Use the topic parameter to focus on a specific area: \
        WORLD, NATION, BUSINESS, TECHNOLOGY, SCIENCE, ENTERTAINMENT, SPORTS, HEALTH. \
        Leave topic empty for top stories.
        """

    let messageStore: any MessageStore
    let log: ActivityLog

    struct Input: ToolInput {
        let topic: String?
        let count: Int?
    }

    struct Output: ToolOutput {
        let articles: [Article]

        struct Article: Codable, Sendable {
            let headline: String
            let source: String
            let url: String
            let published: String
        }
    }

    /// Google News RSS topic paths
    private static let topicPaths: [String: String] = [
        "world": "WORLD",
        "nation": "NATION",
        "business": "BUSINESS",
        "technology": "TECHNOLOGY",
        "science": "SCIENCE",
        "entertainment": "ENTERTAINMENT",
        "sports": "SPORTS",
        "health": "HEALTH",
    ]

    func call(_ input: Input) async throws -> Output {
        let topic = input.topic?.lowercased() ?? ""
        let count = input.count ?? 5

        await log.append(LogEntry(
            agentName: NewsResearcherAgent.displayName,
            type: .toolCall,
            content: "fetch_news(topic=\(topic.isEmpty ? "top_stories" : topic), count=\(count))"
        ))

        // Build Google News RSS URL
        let urlString: String
        if let topicPath = Self.topicPaths[topic] {
            urlString = "https://news.google.com/rss/headlines/section/topic/\(topicPath)?hl=en-US&gl=US&ceid=US:en"
        } else {
            urlString = "https://news.google.com/rss?hl=en-US&gl=US&ceid=US:en"
        }

        guard let url = URL(string: urlString) else {
            throw ToolError.invalidInput("Could not construct RSS URL")
        }

        let rssItems: [RSSFetcher.Item]
        do {
            rssItems = try await RSSFetcher.fetch(url: url, maxItems: count)
        } catch {
            await log.append(LogEntry(
                agentName: NewsResearcherAgent.displayName,
                type: .error,
                content: "fetch_news RSS fetch failed: \(error.localizedDescription)"
            ))
            throw error
        }

        let articles = rssItems.map { Output.Article(
            headline: $0.title,
            source: $0.source,
            url: $0.link,
            published: $0.pubDate
        )}

        // Publish as AgentMessages for downstream agents
        for article in articles {
            try await messageStore.publish(NewsHeadline(
                headline: article.headline,
                source: article.source,
                category: topic.isEmpty ? "top_stories" : topic,
                summary: "From \(article.source), published \(article.published)"
            ))
        }

        await log.append(LogEntry(
            agentName: NewsResearcherAgent.displayName,
            type: .toolResult,
            content: "fetch_news -> \(articles.count) articles from Google News",
            detail: articles.enumerated().map { "\($0 + 1). \($1.headline) (\($1.source))\n   \($1.published)\n   \($1.url)" }
                .joined(separator: "\n")
        ))

        return Output(articles: articles)
    }
}

struct SearchNewsTool: Tool {
    static let name = "search_news"
    static let description = """
        Search the web for specific news stories by keyword. Use this when you want \
        to find news about a specific topic, event, or person rather than browsing \
        headlines by category.
        """

    let messageStore: any MessageStore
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
            agentName: NewsResearcherAgent.displayName,
            type: .toolCall,
            content: "search_news(query=\"\(input.query)\")"
        ))

        let webResults: [WebSearch.Result]
        do {
            webResults = try await WebSearch.search(query: "\(input.query) news today", maxResults: 8)
        } catch {
            await log.append(LogEntry(
                agentName: NewsResearcherAgent.displayName,
                type: .error,
                content: "search_news failed: \(error.localizedDescription)"
            ))
            throw error
        }

        let results = webResults.map { Output.SearchResult(
            title: $0.title,
            snippet: $0.snippet,
            url: $0.url
        )}

        await log.append(LogEntry(
            agentName: NewsResearcherAgent.displayName,
            type: .toolResult,
            content: "search_news -> \(results.count) web results",
            detail: results.enumerated().map { "\($0 + 1). \($1.title)\n   \($1.snippet)\n   \($1.url)" }
                .joined(separator: "\n")
        ))

        return Output(results: results)
    }
}

enum ToolError: Error, Sendable {
    case invalidInput(String)
    case networkError(String)
}

func makeFetchNewsAnyTool(messageStore: any MessageStore, log: ActivityLog) -> AnyTool {
    AnyTool(
        FetchNewsTool(messageStore: messageStore, log: log),
        inputSchema: .object(
            properties: [
                "topic": .string(description: "News topic: WORLD, NATION, BUSINESS, TECHNOLOGY, SCIENCE, ENTERTAINMENT, SPORTS, HEALTH. Leave empty for top stories."),
                "count": .integer(description: "Number of articles to return (default 5, max 15)"),
            ],
            required: [],
            description: nil
        )
    )
}

func makeSearchNewsAnyTool(messageStore: any MessageStore, log: ActivityLog) -> AnyTool {
    AnyTool(
        SearchNewsTool(messageStore: messageStore, log: log),
        inputSchema: .object(
            properties: [
                "query": .string(description: "Search query for news — events, people, topics"),
            ],
            required: ["query"],
            description: nil
        )
    )
}
