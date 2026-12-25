import Foundation
import StructuredFieldValues

struct Parameters: Codable {
    var a: Int?
    var b: String?
    var c: Bool?
    var d: Double?
}

struct ItemField<Value: Codable>: StructuredFieldValue {
    static var structuredFieldType: StructuredFieldType { .item }
    var item: Value
    var parameters: Parameters?
}

struct Member<Value: Codable>: Codable {
    var item: Value
    var parameters: [String: Int]

    private enum Names: String, CodingKey { case item, parameters }
    struct Name: CodingKey {
        let stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    init(item: Value, parameters: [String: Int]) {
        self.item = item
        self.parameters = parameters
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Names.self)
        item = try container.decode(Value.self, forKey: .item)
        parameters = try container.decode([String: Int].self, forKey: .parameters)
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: Names.self)
        try container.encode(item, forKey: .item)
        var nested = container.nestedContainer(keyedBy: Name.self, forKey: .parameters)
        for (name, value) in parameters.sorted(by: { $0.key < $1.key }) { try nested.encode(value, forKey: Name(stringValue: name)) }
    }
}

struct ListField<Value: Codable>: StructuredFieldValue {
    static var structuredFieldType: StructuredFieldType { .list }
    var items: [Value]
}

struct Inner: Codable {
    var items: [Int]
    var parameters: Parameters
}

struct Entries: StructuredFieldValue {
    static var structuredFieldType: StructuredFieldType { .dictionary }
    var a: Int?
    var b: String?
    var c: [Int]?
    var d: ItemField<Bool>?
    var key: Double?
}

struct Map<Value: Codable>: StructuredFieldValue {
    static var structuredFieldType: StructuredFieldType { .dictionary }
    var entries: [(String, Value)]

    init(_ entries: [(String, Value)]) { self.entries = entries }

    struct Name: CodingKey {
        let stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Name.self)
        entries = try container.allKeys.map { ($0.stringValue, try container.decode(Value.self, forKey: $0)) }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: Name.self)
        for (name, value) in entries { try container.encode(value, forKey: Name(stringValue: name)) }
    }
}

enum Coding {
    static func shown(_ value: Any) -> String {
        switch value {
        case let value as Double: return "double \(value.bitPattern)"
        case let value as Float: return "float \(value.bitPattern)"
        case let value as Date: return "date \(value.timeIntervalSince1970.bitPattern)"
        case let value as Data: return "data \(value.map { String($0) }.joined(separator: " "))"
        case let value as String: return Described.text(value)
        case let value as DisplayString: return "display \(Described.text(value.rawValue))"
        case let value as [String: Int]: return value.sorted { $0.key < $1.key }.map { "\(Described.text($0.key)): \($0.value)" }.joined(separator: ", ")
        default: break
        }
        if value is Decimal { return "Decimal \(value)" }
        let mirror = Mirror(reflecting: value)
        switch mirror.displayStyle {
        case .optional: return mirror.children.first.map { shown($0.value) } ?? "nil"
        case .struct, .collection, .tuple:
            return "(" + mirror.children.map { "\($0.label ?? "") \(shown($0.value))" }.joined(separator: ", ") + ")"
        default: return "\(value)"
        }
    }

    static func decoded<Value: StructuredFieldValue>(_ type: Value.Type, _ bytes: [UInt8], lowercase: Bool = false) -> String {
        var decoder = StructuredFieldValueDecoder()
        if lowercase { decoder.keyDecodingStrategy = .lowercase }
        return "\(type): " + Described.result { shown(try decoder.decode(type, from: bytes)) }
    }

    static func decode(_ bytes: [UInt8]) -> String {
        [
            decoded(ItemField<Bool>.self, bytes), decoded(ItemField<Int>.self, bytes), decoded(ItemField<Int8>.self, bytes),
            decoded(ItemField<UInt>.self, bytes), decoded(ItemField<Double>.self, bytes), decoded(ItemField<Float>.self, bytes),
            decoded(ItemField<String>.self, bytes), decoded(ItemField<Data>.self, bytes), decoded(ItemField<Date>.self, bytes),
            decoded(ItemField<Decimal>.self, bytes), decoded(ItemField<DisplayString>.self, bytes),
            decoded(ListField<Int>.self, bytes), decoded(ListField<String>.self, bytes), decoded(ListField<Member<Int>>.self, bytes),
            decoded(ListField<[Int]>.self, bytes), decoded(ListField<Inner>.self, bytes),
            decoded(Entries.self, bytes), decoded(Entries.self, bytes, lowercase: true), decoded(Map<Int>.self, bytes),
            decoded(Map<Member<String>>.self, bytes), decoded(Map<[Int]>.self, bytes),
        ].joined(separator: "\n")
    }

    static func round<Value: StructuredFieldValue>(_ value: Value, lowercase: Bool = false) -> String {
        var encoder = StructuredFieldValueEncoder()
        if lowercase { encoder.keyEncodingStrategy = .lowercase }
        return "\(Value.self): " + Described.result {
            let written = try encoder.encode(value)
            return Described.written(written) + "\n" + decoded(Value.self, written, lowercase: lowercase)
        }
    }

    static func integer(_ random: inout Random) -> Int {
        random.chance(60) ? random.number(-1000...1000) : Int(random.pick(Writing.integers))
    }

    static func double(_ random: inout Random) -> Double {
        random.chance(20) ? random.pick([0, -0.0, 0.1, 0.0005, 1.0005, -999_999_999_999.999, 1e-9]) : Double(random.number(-1_000_000_000...1_000_000_000)) / Double(random.pick([1, 10, 1000, 10000]))
    }

    static func parameters(_ random: inout Random) -> Parameters? {
        guard random.chance(40) else { return nil }
        return Parameters(
            a: random.chance(50) ? integer(&random) : nil, b: random.chance(50) ? Writing.text(&random) : nil,
            c: random.chance(50) ? random.chance(50) : nil, d: random.chance(50) ? double(&random) : nil)
    }

    static func item<Value: Codable>(_ value: Value, _ random: inout Random) -> ItemField<Value> {
        ItemField(item: value, parameters: parameters(&random))
    }

    static func some<Value>(_ random: inout Random, _ make: (inout Random) -> Value) -> [Value] {
        (0..<random.number(0...3)).map { _ in make(&random) }
    }

    static func named<Value>(_ random: inout Random, _ make: (inout Random) -> Value) -> [(String, Value)] {
        let names = ["a", "b", "c", "d", "Key", "*k", "A", "a b", ""]
        var used: Set<String> = []
        return some(&random) { random in (random.pick(names), make(&random)) }.filter { used.insert($0.0).inserted }
    }

    static func members(_ random: inout Random) -> [String: Int] {
        Dictionary(named(&random) { integer(&$0) }, uniquingKeysWith: { first, _ in first })
    }

    static func encode(_ seed: UInt64) -> String {
        var random = Random(seed: seed)
        let decimal = Decimal(sign: random.chance(30) ? .minus : .plus, exponent: -random.number(0...4), significand: Decimal(random.pick([0, 1, 5, 1005, 123_456_789, 999_999_999_999])))
        let date = Date(timeIntervalSince1970: Double(random.pick(Writing.integers) / 1000) + random.pick([0, 0.5]))
        let data = Data((0..<random.number(0...9)).map { _ in UInt8(random.number(0...255)) })
        var found: [String] = []
        switch random.number(0...3) {
        case 0:
            found += [
                round(item(random.chance(50), &random)), round(item(integer(&random), &random)),
                round(item(UInt.max - UInt(random.number(0...1)), &random)), round(item(double(&random), &random)),
                round(item(Float(double(&random)), &random)), round(item(Writing.text(&random), &random)),
            ]
        case 1:
            found += [
                round(item(data, &random)), round(item(date, &random)), round(item(decimal, &random)),
                round(item(DisplayString(rawValue: Writing.text(&random)), &random)),
                round(ListField(items: [data])), round(ListField(items: [date])), round(ListField(items: [decimal])),
                round(ListField(items: [DisplayString(rawValue: Writing.text(&random))])), round(ItemField(item: [1, 2], parameters: nil)),
            ]
        case 2:
            found += [
                round(ListField(items: some(&random) { integer(&$0) })), round(ListField(items: some(&random) { Writing.text(&$0) })),
                round(ListField(items: some(&random) { random in Member(item: integer(&random), parameters: members(&random)) })),
                round(ListField(items: some(&random) { random in some(&random) { integer(&$0) } })),
                round(ListField(items: some(&random) { random in Inner(items: some(&random) { integer(&$0) }, parameters: parameters(&random) ?? Parameters()) })),
            ]
        default:
            let entries = Entries(
                a: random.chance(50) ? integer(&random) : nil, b: random.chance(50) ? Writing.text(&random) : nil,
                c: random.chance(50) ? some(&random) { integer(&$0) } : nil, d: random.chance(50) ? item(random.chance(50), &random) : nil,
                key: random.chance(50) ? double(&random) : nil)
            found += [
                round(entries), round(entries, lowercase: true), round(Map(named(&random) { integer(&$0) })),
                round(Map(named(&random) { integer(&$0) }), lowercase: true),
                round(Map(named(&random) { random in Member(item: Writing.text(&random), parameters: members(&random)) })),
                round(Map(named(&random) { random in some(&random) { integer(&$0) } })),
            ]
        }
        return found.joined(separator: "\n")
    }
}
