struct Field {
    var bytes: [UInt8]
    let choices: UInt64
    var readsAfterRefusal = true

    var shown: String {
        String(decoding: bytes.flatMap { $0 >= 32 && $0 < 127 ? [$0] : Array("<\($0)>".utf8) }, as: UTF8.self) + "  [values \(choices)]"
    }

    static let causes: [(name: String, without: (Field) -> Field)] = [
        ("a parser read again after it refused", { field in
            var field = field
            field.readsAfterRefusal = false
            return field
        }),
    ]

    init(_ random: inout Random) {
        choices = random.next()
        var text: String
        switch random.number(0...2) {
        case 0: text = Self.item(&random)
        case 1: text = (0..<random.number(1...4)).map { _ in Self.member(&random) }.joined(separator: Self.comma(&random))
        default:
            text = (0..<random.number(1...4)).map { _ in
                let key = Self.key(&random)
                return random.chance(25) ? key + Self.parameters(&random) : key + "=" + Self.member(&random)
            }.joined(separator: Self.comma(&random))
        }
        if random.chance(10) { text = random.pick([" ", "  ", "\t"]) + text }
        if random.chance(10) { text += random.pick([" ", "  ", "\t", ",", ", ", ";"]) }
        bytes = Array(text.utf8)
        if random.chance(35) {
            for _ in 0..<random.pick([1, 1, 1, 2, 3]) { Self.alter(&bytes, &random) }
        }
    }

    static func comma(_ random: inout Random) -> String {
        random.pick([", ", ", ", ", ", ",", " , ", "\t,\t", ",  ", ",,", " "])
    }

    static func member(_ random: inout Random) -> String {
        guard random.chance(25) else { return item(&random) }
        let items = (0..<random.number(0...3)).map { _ in item(&random) }
        return "(" + random.pick(["", "", " ", "  ", "\t"]) + items.joined(separator: random.pick([" ", " ", " ", "  ", "", "\t", ","]))
            + random.pick(["", "", " ", "\t"]) + ")" + parameters(&random)
    }

    static func item(_ random: inout Random) -> String {
        bare(&random) + parameters(&random)
    }

    static func parameters(_ random: inout Random) -> String {
        guard random.chance(35) else { return "" }
        return (0..<random.number(1...3)).map { _ in
            ";" + random.pick(["", "", "", " ", "  ", "\t"]) + key(&random) + (random.chance(70) ? "=" + bare(&random) : "")
        }.joined()
    }

    static func key(_ random: inout Random) -> String {
        random.pick(["a", "a", "b", "c", "d", "key", "*", "*k", "a-b", "a_b", "a.b", "a1", "q*", "a", "b", "c", "A", "Ab", "1a", "-a", "é", "", "a b", "a:"])
    }

    static func digits(_ random: inout Random, _ count: Int) -> String {
        random.chance(30) ? String(repeating: random.pick(["9", "0", "1"]), count: count) : (0..<count).map { _ in String(random.number(0...9)) }.joined()
    }

    static func number(_ random: inout Random) -> String {
        random.pick(["", "", "", "-"]) + digits(&random, random.pick([1, 1, 2, 3, 5, 10, 12, 13, 14, 15, 15, 16, 19, 20, 25]))
    }

    static func decimal(_ random: inout Random) -> String {
        random.pick(["", "", "-"]) + digits(&random, random.pick([1, 1, 2, 3, 6, 11, 12, 12, 13, 0])) + "." + digits(&random, random.pick([1, 1, 2, 3, 3, 4, 0]))
    }

    static func some(_ random: inout Random, _ pieces: [String], _ most: Int = 5) -> String {
        (0..<random.number(0...most)).map { _ in random.pick(pieces) }.joined()
    }

    static func bare(_ random: inout Random) -> String {
        switch random.number(0...9) {
        case 0: return number(&random)
        case 1: return decimal(&random)
        case 2: return "\"" + some(&random, ["a", "b c", " ", "\\\"", "\\\\", "x", "~", "!", ";", ",", "=", "(", "a", "b", "é", "\\n", "\\", "\t", "\u{7F}", "\u{1}"]) + (random.chance(95) ? "\"" : "")
        case 3: return random.pick(["a", "A", "*", "foo", "text/html", "a:b", "a/b", "x-y", "a.b", "a_b", "a%b", "a!#$&'*+-.^`|~", "gzip", "br", "W/x", "_a", "é", "a\"", "a=", "a@"]) + (random.chance(20) ? some(&random, ["a", "Z", "0", "/", ":", "!"]) : "")
        case 4: return ":" + some(&random, ["aGVsbG8", "aGVsbG8=", "YWI=", "YQ==", "A", "=", "+", "/", "AAAA", " ", "-", "_", "é"], 3) + (random.chance(95) ? ":" : "")
        case 5: return random.pick(["?0", "?1", "?0", "?1", "?", "?2", "?true", "??", "?-1"])
        case 6: return "@" + (random.chance(80) ? number(&random) : random.pick([decimal(&random), "", "-", "a", "@1", " 1"]))
        case 7: return "%" + (random.chance(95) ? "\"" : "") + some(&random, ["a", " ", "b", "%c3%bc", "%e2%82%ac", "%f0%9f%98%80", "%00", "%22", "%25", "%C3%BC", "%c3", "%ff", "%ed%a0%80", "%c0%af", "%g0", "%1", "%", "é", "\\", "\"", "\t"]) + (random.chance(95) ? "\"" : "")
        case 8: return number(&random)
        default: return random.pick(["", "1", "a", "\"\"", "::", "()", "@", "%", "-", ".5", "1.", "+1", "01", "-0", "-0.0", "00.10", "1..2", "1e3", "'a'", "{a}", "<a>", "\\", ",", ";", "="])
        }
    }

    static func alter(_ bytes: inout [UInt8], _ random: inout Random) {
        let pieces: [[UInt8]] = [" ", "\t", ",", ";", "=", "(", ")", "\"", ":", "?", "@", "%", "\\", ".", "-", "*", "a", "1", "A", "\r", "\n", "é"].map { Array($0.utf8) }
            + [[0], [127], [128], [195], [255], [239, 187, 191]]
        let place = random.number(0...bytes.count)
        switch random.number(0...4) {
        case 0, 1: bytes.insert(contentsOf: random.pick(pieces), at: place)
        case 2: bytes.removeSubrange(place..<min(bytes.count, place + random.number(1...3)))
        case 3: bytes.removeSubrange(place...)
        default:
            let moved = Array(bytes[place..<min(bytes.count, place + random.number(1...8))])
            bytes.insert(contentsOf: moved, at: random.number(0...bytes.count))
        }
    }
}
