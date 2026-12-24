import Foundation
import RawStructuredFieldValues
import StructuredFieldValues
import Testing

@Suite struct `StructuredFieldValues Tests` {

    private func item(_ text: String) throws -> Item {
        var parser = StructuredFieldValueParser(Array(text.utf8))
        return try parser.parseItemFieldValue()
    }

    private func text(_ item: Item) throws -> String {
        var serializer = StructuredFieldValueSerializer()
        return String(decoding: try serializer.writeItemFieldValue(item), as: UTF8.self)
    }

    @Test(
        arguments: [
            ("", .invalidItem), ("(", .invalidItem), ("é", .invalidItem), ("a é", .invalidTrailingBytes),
            ("-", .invalidIntegerOrDecimal), ("1.", .invalidIntegerOrDecimal), ("1.2345", .invalidIntegerOrDecimal),
            ("1234567890123456", .invalidIntegerOrDecimal), ("1234567890123.0", .invalidIntegerOrDecimal),
            ("\"a", .invalidString), ("\"\\a\"", .invalidString), ("\"é\"", .invalidString),
            (":a", .invalidByteSequence), (":a b:", .invalidByteSequence), ("?2", .invalidBoolean),
            ("@", .invalidIntegerOrDecimal), ("@-x", .invalidIntegerOrDecimal), ("@1.5", .invalidDate),
            ("@1234567890123456", .invalidDate), ("%a", .invalidDisplayString), ("%\"%C3\"", .invalidDisplayString),
            ("%\"%c3\"", .invalidDisplayString), ("a;B", .invalidKey), ("a;b=", .invalidItem),
        ] as [(String, StructuredHeaderError)]
    )
    func `an item that cannot be read names its kind`(text: String, error: StructuredHeaderError) {
        #expect(throws: error) { try item(text) }
    }

    @Test(
        arguments: [
            ("a,", .invalidList), ("a b", .invalidList), ("(a", .invalidInnerList), ("( ", .invalidItem),
            ("(a\"b\")", .invalidInnerList), ("a, ,b", .invalidItem),
        ] as [(String, StructuredHeaderError)]
    )
    func `a list that cannot be read names what is wrong`(text: String, error: StructuredHeaderError) {
        #expect(throws: error) {
            var parser = StructuredFieldValueParser(Array(text.utf8))
            _ = try parser.parseListFieldValue()
        }
    }

    @Test(
        arguments: [("a=1,", .invalidList), ("a=1 b", .invalidDictionary), ("A=1", .invalidKey)]
            as [(String, StructuredHeaderError)]
    )
    func `a dictionary that cannot be read names what is wrong`(text: String, error: StructuredHeaderError) {
        #expect(throws: error) {
            var parser = StructuredFieldValueParser(Array(text.utf8))
            _ = try parser.parseDictionaryFieldValue()
        }
    }

    @Test(arguments: ["", "aGVsbG8=", "aGVsbG8", "a", "====", "a=b"])
    func `a byte sequence keeps its text, whether it is base64 or not`(content: String) throws {
        let item = try item(":\(content):")
        #expect(item.rfc9651BareItem == .undecodedByteSequence(content))
        #expect(try text(item) == ":\(content):")
    }

    @Test(
        arguments: [
            ("1.0", 10, -1, "1.0"), ("1.00", 100, -2, "1.0"), ("-1.250", -1250, -3, "-1.25"),
            ("-0.0", 0, -1, "0.0"), ("999999999999.999", 999_999_999_999_999, -3, "999999999999.999"),
        ] as [(String, Int, Int, String)]
    )
    func `a decimal keeps the digits it came with`(
        source: String,
        mantissa: Int,
        exponent: Int,
        canonical: String
    ) throws {
        let decimal = PseudoDecimal(mantissa: mantissa, exponent: exponent)
        #expect(try item(source).rfc9651BareItem == .decimal(decimal))
        #expect(String(decimal) == canonical)
        #expect(Double(decimal) == Double(source))
    }

    @Test func `a decimal is rounded after it is multiplied by a thousand`() throws {
        let half = 1.0015
        let rounded = Int((half * 1000).rounded(.toNearestOrEven))
        #expect(try PseudoDecimal(half) == PseudoDecimal(mantissa: rounded, exponent: -3))
        #expect(String(PseudoDecimal(mantissa: 999_999_999_999, exponent: 0)) == "999999999999.0")
        let large = 1e12
        #expect(throws: StructuredHeaderError.invalidIntegerOrDecimal) { try PseudoDecimal(large) }
    }

    @Test func `a value outside the limits of RFC 9651 is not written`() {
        let refused: [(RFC9651BareItem, StructuredHeaderError)] = [
            (.integer(1_000_000_000_000_000), .invalidIntegerOrDecimal), (.date(-1_000_000_000_000_000), .invalidDate),
            (.string("é"), .invalidString), (.token("a b"), .invalidToken), (.token(""), .invalidToken),
        ]
        for (value, error) in refused {
            #expect(throws: error) { try text(Item(bareItem: value, parameters: [:])) }
        }
        #expect(throws: StructuredHeaderError.invalidKey) { try text(Item(bareItem: .integer(1), parameters: ["A": 1])) }
    }

    @Test func `an empty key is written as it is`() throws {
        #expect(try text(Item(bareItem: .integer(1), parameters: ["": 2])) == "1;=2")
    }

    @Test func `a map keeps each entry of a literal and the first place of a key`() {
        var map: OrderedMap<String, Int> = ["a": 1, "b": 2, "a": 3]
        #expect(map.count == 3)
        map["a"] = 4
        #expect(map.map(\.0) == ["a", "b", "a"])
        #expect(map.map(\.1) == [4, 2, 3])
        map.swapAt(map.startIndex, map.index(after: map.startIndex))
        #expect(map.map(\.0) == ["b", "a", "a"])
    }

    @Test func `a parser is used up by the field it read`() throws {
        var parser = StructuredFieldValueParser(Array(" a, b ".utf8))
        #expect(try parser.parseListFieldValue().count == 2)
        #expect(try parser.parseListFieldValue().isEmpty)
        #expect(throws: StructuredHeaderError.invalidItem) { try parser.parseItemFieldValue() }
    }

    struct Field: StructuredFieldValue, Equatable {
        static let structuredFieldType: StructuredFieldType = .dictionary
        var data: Data
        var amount: Decimal
        var day: Date
        var name: DisplayString
        var words: [String]
    }

    @Test func `Foundation's values are coded as members of a dictionary`() throws {
        let field = Field(
            data: Data("hello".utf8),
            amount: Decimal(sign: .minus, exponent: -2, significand: 125),
            day: Date(timeIntervalSince1970: 1_659_578_233),
            name: DisplayString(rawValue: "ü"),
            words: ["tok", "a b"]
        )
        let text = "data=:aGVsbG8=:, amount=-1.25, day=@1659578233, name=%\"%c3%bc\", words=(tok \"a b\")"
        #expect(String(decoding: try StructuredFieldValueEncoder().encode(field), as: UTF8.self) == text)
        #expect(try StructuredFieldValueDecoder().decode(Field.self, from: Array(text.utf8)) == field)
    }
}
