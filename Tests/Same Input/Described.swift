import RawStructuredFieldValues

enum Described {
    static func text(_ string: String) -> String {
        "\"" + string.unicodeScalars.map { $0.value >= 32 && $0.value < 127 ? String($0) : "<\($0.value)>" }.joined() + "\""
    }

    static func decimal(_ value: PseudoDecimal) -> String {
        "decimal \(value.mantissa)e\(value.exponent) text \(String(value)) double \(Double(value).bitPattern)"
    }

    static func bare(_ value: RFC9651BareItem) -> String {
        switch value {
        case .bool(let value): "bool \(value)"
        case .integer(let value): "integer \(value)"
        case .decimal(let value): decimal(value)
        case .string(let value): "string \(text(value))"
        case .undecodedByteSequence(let value): "bytes \(text(value))"
        case .token(let value): "token \(text(value))"
        case .date(let value): "date \(value)"
        case .displayString(let value): "display string \(text(value))"
        }
    }

    static func parameters(_ map: OrderedMap<String, RFC9651BareItem>) -> String {
        "{" + map.map { "\(text($0.0)): \(bare($0.1))" }.joined(separator: "; ") + "}"
    }

    static func item(_ item: Item) -> String {
        bare(item.rfc9651BareItem) + " " + parameters(item.rfc9651Parameters)
    }

    static func member(_ member: ItemOrInnerList) -> String {
        switch member {
        case .item(let value): item(value)
        case .innerList(let list): "(" + list.bareInnerList.map { item($0) }.joined(separator: ", ") + ") " + parameters(list.rfc9651Parameters)
        }
    }

    static func list(_ list: [ItemOrInnerList]) -> String {
        "[" + list.map { member($0) }.joined(separator: " | ") + "]"
    }

    static func dictionary(_ map: OrderedMap<String, ItemOrInnerList>) -> String {
        "{" + map.map { "\(text($0.0)): \(member($0.1))" }.joined(separator: " | ") + "} count \(map.count)"
    }

    static func written(_ bytes: [UInt8]) -> String {
        text(String(decoding: bytes, as: UTF8.self)) + " of \(bytes.count)"
    }

    static func result(_ body: () throws -> String) -> String {
        do { return try body() } catch { return "refused: \(error)" }
    }
}
