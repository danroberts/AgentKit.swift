/// A lightweight representation of JSON Schema for tool input/output definitions.
public indirect enum JSONSchema: Sendable, Hashable {
    case string(description: String? = nil)
    case number(description: String? = nil)
    case integer(description: String? = nil)
    case boolean(description: String? = nil)
    case object(properties: [String: JSONSchema], required: [String] = [], description: String? = nil)
    case array(items: JSONSchema, description: String? = nil)
    case enumeration(values: [String], description: String? = nil)
    case nullable(JSONSchema)
}

// MARK: - Codable

extension JSONSchema: Codable {
    private enum CodingKeys: String, CodingKey {
        case type, description, properties, required, items
        case nullable
        case enumValues = "enum"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decodeIfPresent(String.self, forKey: .type)
        let description = try container.decodeIfPresent(String.self, forKey: .description)

        switch type {
        case "string":
            if let values = try container.decodeIfPresent([String].self, forKey: .enumValues) {
                self = .enumeration(values: values, description: description)
            } else {
                self = .string(description: description)
            }
        case "number":
            self = .number(description: description)
        case "integer":
            self = .integer(description: description)
        case "boolean":
            self = .boolean(description: description)
        case "object":
            let properties = try container.decodeIfPresent([String: JSONSchema].self, forKey: .properties) ?? [:]
            let required = try container.decodeIfPresent([String].self, forKey: .required) ?? []
            self = .object(properties: properties, required: required, description: description)
        case "array":
            let items = try container.decode(JSONSchema.self, forKey: .items)
            self = .array(items: items, description: description)
        default:
            if let nullable = try container.decodeIfPresent(Bool.self, forKey: .nullable), nullable {
                // Try to decode the inner schema minus the nullable flag
                self = .nullable(.string(description: description))
            } else {
                self = .string(description: description)
            }
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case .string(let desc):
            try container.encode("string", forKey: .type)
            try container.encodeIfPresent(desc, forKey: .description)
        case .number(let desc):
            try container.encode("number", forKey: .type)
            try container.encodeIfPresent(desc, forKey: .description)
        case .integer(let desc):
            try container.encode("integer", forKey: .type)
            try container.encodeIfPresent(desc, forKey: .description)
        case .boolean(let desc):
            try container.encode("boolean", forKey: .type)
            try container.encodeIfPresent(desc, forKey: .description)
        case .object(let properties, let required, let desc):
            try container.encode("object", forKey: .type)
            try container.encodeIfPresent(desc, forKey: .description)
            if !properties.isEmpty {
                try container.encode(properties, forKey: .properties)
            }
            if !required.isEmpty {
                try container.encode(required, forKey: .required)
            }
        case .array(let items, let desc):
            try container.encode("array", forKey: .type)
            try container.encodeIfPresent(desc, forKey: .description)
            try container.encode(items, forKey: .items)
        case .enumeration(let values, let desc):
            try container.encode("string", forKey: .type)
            try container.encodeIfPresent(desc, forKey: .description)
            try container.encode(values, forKey: .enumValues)
        case .nullable(let inner):
            try inner.encode(to: encoder)
            var nested = encoder.container(keyedBy: CodingKeys.self)
            try nested.encode(true, forKey: .nullable)
        }
    }
}
