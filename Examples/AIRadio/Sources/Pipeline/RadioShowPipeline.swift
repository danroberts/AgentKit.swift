import AgentKit
import Foundation

func makeRadioShowPipeline(messageStore: any MessageStore, log: ActivityLog) -> Pipeline {
    Pipeline("ai_radio_show") {
        Parallel {
            MusicResearcherAgent(messageStore: messageStore, log: log)
            NewsResearcherAgent(messageStore: messageStore, log: log)
        }
        Step(ProducerAgent(log: log))
        Step(DJAgent(log: log))
    }
    .trace(.enabled(level: .info))
}
