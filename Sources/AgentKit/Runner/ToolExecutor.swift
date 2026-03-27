import Foundation

/// Executes tool calls from an LLM response, returning tool result messages.
struct ToolExecutor: Sendable {
    let tools: [String: AnyTool]

    init(toolSet: ToolSet) {
        self.tools = Dictionary(uniqueKeysWithValues: toolSet.tools.map { ($0.definition.name, $0) })
    }

    /// Execute all tool calls in parallel, returning a tool result message for each.
    func execute(
        toolCalls: [ToolUseContent],
        context: ToolContext
    ) async throws -> [Message] {
        try await withThrowingTaskGroup(of: (String, Message).self) { group in
            for call in toolCalls {
                group.addTask {
                    let resultMessage = await self.executeSingle(call: call, context: context)
                    return (call.id, resultMessage)
                }
            }

            var results: [(String, Message)] = []
            for try await result in group {
                results.append(result)
            }

            // Return results in the same order as the original tool calls
            let resultMap = Dictionary(uniqueKeysWithValues: results)
            return toolCalls.map { call in
                resultMap[call.id]!
            }
        }
    }

    private func executeSingle(call: ToolUseContent, context: ToolContext) async -> Message {
        guard let tool = tools[call.name] else {
            return Message.toolResult(
                toolCallID: call.id,
                content: "Error: Tool '\(call.name)' not found"
            )
        }

        do {
            let result = try await tool.execute(inputJSONString: call.argumentsJSON, context: context)
            return Message.toolResult(toolCallID: call.id, content: result)
        } catch {
            return Message(
                role: .tool,
                content: [.toolResult(ToolResultContent(
                    toolCallID: call.id,
                    content: "Error executing \(call.name): \(error.localizedDescription)",
                    isError: true
                ))]
            )
        }
    }
}
