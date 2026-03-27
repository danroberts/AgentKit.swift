/// The schema definition of a tool, sent to the LLM so it knows what tools are available.
public struct ToolDefinition: Sendable, Codable, Equatable {
    public let name: String
    public let description: String
    public let inputSchema: JSONSchema

    public init(name: String, description: String, inputSchema: JSONSchema) {
        self.name = name
        self.description = description
        self.inputSchema = inputSchema
    }
}
