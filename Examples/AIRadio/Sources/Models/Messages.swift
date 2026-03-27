import AgentKit
import Foundation

// MARK: - Music Researcher -> Producer

struct MusicRecommendation: AgentMessage {
    static let channel = "music_recommendations"

    let id: UUID
    let title: String
    let artist: String
    let genre: String
    let reason: String
    var priority: MessagePriority = .normal
    var expiresAt: Date? = nil

    init(title: String, artist: String, genre: String, reason: String) {
        self.id = UUID()
        self.title = title
        self.artist = artist
        self.genre = genre
        self.reason = reason
    }
}

// MARK: - News Researcher -> Producer

struct NewsHeadline: AgentMessage {
    static let channel = "news_headlines"

    let id: UUID
    let headline: String
    let source: String
    let category: String
    let summary: String
    var priority: MessagePriority = .normal
    var expiresAt: Date? = Calendar.current.date(byAdding: .hour, value: 6, to: .now)

    init(headline: String, source: String, category: String, summary: String) {
        self.id = UUID()
        self.headline = headline
        self.source = source
        self.category = category
        self.summary = summary
    }
}

// MARK: - Producer -> DJ

struct ShowRundown: AgentMessage {
    static let channel = "show_rundown"

    let id: UUID
    let segments: [Segment]
    var priority: MessagePriority = .high
    var expiresAt: Date? = nil

    init(segments: [Segment]) {
        self.id = UUID()
        self.segments = segments
    }

    struct Segment: Codable, Sendable {
        let type: SegmentType
        let title: String
        let content: String
        let durationSeconds: Int

        enum SegmentType: String, Codable, Sendable {
            case music
            case news
            case banter
            case intro
            case outro
        }
    }
}

// MARK: - DJ Output

struct DJScript: AgentMessage {
    static let channel = "dj_script"

    let id: UUID
    let showTitle: String
    let fullScript: String
    var priority: MessagePriority = .high
    var expiresAt: Date? = nil

    init(showTitle: String, fullScript: String) {
        self.id = UUID()
        self.showTitle = showTitle
        self.fullScript = fullScript
    }
}
