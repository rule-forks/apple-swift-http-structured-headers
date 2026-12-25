import RawStructuredFieldValues

enum Writing {
    static let texts = [
        "", "a", "A", "*", "1a", "a b", "a-b", "a_b.c*", "text/html", "a:b", "Ab", "-a", "a\"b", "a\\b", "a\tb", "a\nb", "\u{0}", "\u{7F}", "é", "日本", "\u{1F600}",
        "100%", "a;b", "a,b", "a=b", " led", "ended ", "?1", "@1", ":x:", "\"q\"",
    ]

    static let integers: [Int64] = [
        0, 1, -1, 42, 999_999_999_999_999, -999_999_999_999_999, 1_000_000_000_000_000, -1_000_000_000_000_000, .max, .min,
    ]

    static func text(_ random: inout Random) -> String {
        random.chance(75) ? random.pick(texts) : (0..<random.number(0...6)).map { _ in random.pick(texts) }.joined()
    }

    static func key(_ random: inout Random) -> String {
        random.chance(85) ? random.pick(["a", "b", "c", "d", "key", "*k", "a-b", "a_b.c"]) : random.pick(texts)
    }

    static func decimal(_ random: inout Random) -> PseudoDecimal {
        let exponent = random.number(0...3)
        let limit = [999_999_999_999, 9_999_999_999_999, 99_999_999_999_999, 999_999_999_999_999][exponent]
        let mantissa = random.pick([0, 1, -1, 5, 10, 100, 1000, limit, -limit, limit - 1, random.number(-1_000_000...1_000_000), random.number(-limit...limit)])
        return PseudoDecimal(mantissa: mantissa, exponent: -exponent)
    }

    static func bare(_ random: inout Random) -> RFC9651BareItem {
        switch random.number(0...7) {
        case 0: .bool(random.chance(50))
        case 1: .integer(random.chance(60) ? random.pick(integers) : Int64(random.number(-1_000_000...1_000_000)))
        case 2: .decimal(decimal(&random))
        case 3: .string(text(&random))
        case 4: .undecodedByteSequence(random.pick(["", "aGVsbG8=", "YQ==", "not base64!", "a:b", "é", "=="]))
        case 5: .token(text(&random))
        case 6: .date(random.pick(integers))
        default: .displayString(text(&random))
        }
    }

    static func parameters(_ random: inout Random) -> OrderedMap<String, RFC9651BareItem> {
        var map = OrderedMap<String, RFC9651BareItem>()
        guard random.chance(40) else { return map }
        for _ in 0..<random.number(1...3) { map[key(&random)] = bare(&random) }
        return map
    }

    static func item(_ random: inout Random) -> Item {
        let value = bare(&random)
        return Item(bareItem: value, parameters: parameters(&random))
    }

    static func member(_ random: inout Random) -> ItemOrInnerList {
        guard random.chance(25) else { return .item(item(&random)) }
        var items = BareInnerList()
        for _ in 0..<random.number(0...3) { items.append(item(&random)) }
        return .innerList(InnerList(bareInnerList: items, parameters: parameters(&random)))
    }

    static func values(_ seed: UInt64) -> String {
        var random = Random(seed: seed)
        var serializer = StructuredFieldValueSerializer()
        let item = item(&random)
        let list = (0..<random.number(0...3)).map { _ in member(&random) }
        var map = OrderedMap<String, ItemOrInnerList>()
        for _ in 0..<random.number(0...3) { map[key(&random)] = member(&random) }
        let name = text(&random)
        return [
            Described.item(item), Described.result { Described.written(try serializer.writeItemFieldValue(item)) },
            Described.list(list), Described.result { Described.written(try serializer.writeListFieldValue(list)) },
            Described.dictionary(map), Described.result { Described.written(try serializer.writeDictionaryFieldValue(map)) },
            "after the refusals " + Described.result { Described.written(try serializer.writeItemFieldValue(Item(bareItem: RFC9651BareItem.bool(true), parameters: OrderedMap<String, RFC9651BareItem>()))) },
            "\(Described.text(name)) is a token: \(name.structuredHeadersIsValidToken), literal \(Described.bare(RFC9651BareItem(stringLiteral: name)))",
        ].joined(separator: "\n")
    }

    static func decimals(_ seed: UInt64) -> String {
        var random = Random(seed: seed)
        let scale = Double(random.pick([1, 2, 8, 10, 100, 1000, 2000, 10000]))
        var doubles: [Double] = [
            Double(random.number(-2_000_000...2_000_000)) / scale,
            Double(random.number(-999_999_999_999_999...999_999_999_999_999)) / scale,
            random.pick([0, -0.0, 0.0005, -0.0015, 0.0025, 1.0005, 999_999_999_999.999, -999_999_999_999.999, 999_999_999_999.9994, 123.4565, 1e-300]),
        ]
        if random.chance(1) { doubles.append(random.pick([999_999_999_999.9996, 1e12, -1e13, 1e300, .infinity, .nan])) }
        var found = doubles.map { value in "\(value.bitPattern): " + Described.result { Described.decimal(try PseudoDecimal(value)) } }
        var changed = decimal(&random)
        found.append(Described.decimal(changed))
        let other = decimal(&random)
        found.append("equal \(changed == other), \(changed.exponent == other.exponent)")
        if changed.mantissa.magnitude <= 999_999 { changed.exponent = Int8(-random.number(0...3)) }
        changed.mantissa /= 10
        found.append(Described.decimal(changed))
        return found.joined(separator: "\n")
    }

    static func former(_ seed: UInt64) -> String {
        var random = Random(seed: seed)
        var item = item(&random)
        var serializer = StructuredFieldValueSerializer()
        if case .date = item.rfc9651BareItem, random.chance(90) { item.rfc9651BareItem = 1 }
        if case .displayString = item.rfc9651BareItem, random.chance(90) { item.rfc9651BareItem = 2.5 }
        if item.rfc9651Parameters.contains(where: { pair in isNew(pair.1) }), random.chance(90) {
            item.rfc9651Parameters = ["a": "token"]
        }
        let old = item.bareItem
        let parameters = item.parameters
        var copy = Item(bareItem: old, parameters: parameters)
        var found = ["\(old)", "\(parameters)", Described.item(copy)]
        copy.bareItem = BareItem(stringLiteral: text(&random))
        copy.parameters = ["b": 1, "c": true, "d": 1.5, "e": "x y"]
        found.append(Described.item(copy))
        var list = InnerList(bareInnerList: [copy], parameters: parameters)
        found.append("\(list.parameters)")
        list.parameters = ["f": "g"]
        found.append(Described.member(.innerList(list)))
        found.append(Described.result { Described.written(try serializer.writeItemFieldValue(copy)) })
        return found.joined(separator: "\n")
    }

    static func isNew(_ value: RFC9651BareItem) -> Bool {
        switch value {
        case .date, .displayString: true
        default: false
        }
    }
}
