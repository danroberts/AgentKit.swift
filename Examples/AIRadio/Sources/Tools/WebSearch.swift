import Foundation

// MARK: - HTML Utilities

enum HTMLUtils {
    static func stripHTML(_ input: String) -> String {
        input.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#x27;", with: "'")
            .replacingOccurrences(of: "&#39;", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func regex(pattern: String, in text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else {
            return []
        }
        let nsrange = NSRange(text.startIndex..., in: text)
        let matches = regex.matches(in: text, range: nsrange)

        return matches.map { match in
            (0..<match.numberOfRanges).compactMap { i in
                guard let range = Range(match.range(at: i), in: text) else { return nil }
                return String(text[range])
            }
        }
    }
}

// MARK: - Web Search (DuckDuckGo HTML)

/// Lightweight web search via DuckDuckGo HTML. No API key required.
enum WebSearch {

    struct Result: Sendable {
        let title: String
        let url: String
        let snippet: String
    }

    static func search(query: String, maxResults: Int = 10) async throws -> [Result] {
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://html.duckduckgo.com/html/?q=\(encoded)")
        else {
            return []
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36",
            forHTTPHeaderField: "User-Agent"
        )

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let html = String(data: data, encoding: .utf8) else { return [] }

        return parseResults(html: html, maxResults: maxResults)
    }

    private static func parseResults(html: String, maxResults: Int) -> [Result] {
        var results: [Result] = []

        let titlePattern = #"class="result__a"[^>]*href="([^"]*)"[^>]*>(.*?)</a>"#
        let snippetPattern = #"class="result__snippet"[^>]*>(.*?)</a>"#

        let titleMatches = HTMLUtils.regex(pattern: titlePattern, in: html)
        let snippetMatches = HTMLUtils.regex(pattern: snippetPattern, in: html)

        for (i, titleMatch) in titleMatches.prefix(maxResults).enumerated() {
            guard titleMatch.count >= 3 else { continue }
            let rawURL = titleMatch[1]
            let rawTitle = titleMatch[2]
            let snippet = i < snippetMatches.count && snippetMatches[i].count >= 2
                ? snippetMatches[i][1]
                : ""

            let actualURL = extractURL(from: rawURL)

            results.append(Result(
                title: HTMLUtils.stripHTML(rawTitle),
                url: actualURL,
                snippet: HTMLUtils.stripHTML(snippet)
            ))
        }

        return results
    }

    private static func extractURL(from ddgURL: String) -> String {
        if let range = ddgURL.range(of: "uddg="),
           let decoded = ddgURL[range.upperBound...]
            .components(separatedBy: "&").first?
            .removingPercentEncoding
        {
            return decoded
        }
        return ddgURL
    }
}

// MARK: - RSS Fetcher (Google News)

/// Fetch and parse RSS feeds.
enum RSSFetcher {

    struct Item: Sendable {
        let title: String
        let link: String
        let description: String
        let source: String
        let pubDate: String
    }

    static func fetch(url: URL, maxItems: Int = 10) async throws -> [Item] {
        var request = URLRequest(url: url)
        request.setValue(
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36",
            forHTTPHeaderField: "User-Agent"
        )

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let xml = String(data: data, encoding: .utf8) else { return [] }

        return parseRSS(xml: xml, maxItems: maxItems)
    }

    private static func parseRSS(xml: String, maxItems: Int) -> [Item] {
        var items: [Item] = []

        let itemBlocks = xml.components(separatedBy: "<item>").dropFirst()

        for block in itemBlocks.prefix(maxItems) {
            let title = extractTag("title", from: block)
            let link = extractTag("link", from: block)
            let description = extractTag("description", from: block)
            let source = extractTag("source", from: block)
            let pubDate = extractTag("pubDate", from: block)

            guard !title.isEmpty else { continue }

            items.append(Item(
                title: HTMLUtils.stripHTML(title),
                link: link,
                description: HTMLUtils.stripHTML(description),
                source: source.isEmpty ? "Google News" : HTMLUtils.stripHTML(source),
                pubDate: pubDate
            ))
        }

        return items
    }

    private static func extractTag(_ tag: String, from text: String) -> String {
        let cdataPattern = "<\(tag)[^>]*><!\\[CDATA\\[(.*?)\\]\\]></\(tag)>"
        if let match = HTMLUtils.regex(pattern: cdataPattern, in: text).first, match.count >= 2 {
            return match[1]
        }
        let plainPattern = "<\(tag)[^>]*>(.*?)</\(tag)>"
        if let match = HTMLUtils.regex(pattern: plainPattern, in: text).first, match.count >= 2 {
            return match[1]
        }
        return ""
    }
}
