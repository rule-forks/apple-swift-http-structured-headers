Same(
    make: Field.init,
    show: \.shown,
    causes: Field.causes,
    operations: [
        ("parse as an item", { try Parsing.item($0.bytes) }),
        ("parse as a list", { try Parsing.list($0.bytes) }),
        ("parse as a dictionary", { try Parsing.dictionary($0.bytes) }),
        ("parse twice with one parser", { Parsing.twice($0.bytes, afterRefusal: $0.readsAfterRefusal) }),
        ("write what was parsed, and parse it again", { try Parsing.again($0.bytes) }),
        ("write made values with one serializer", { Writing.values($0.choices) }),
        ("make decimals", { Writing.decimals($0.choices) }),
        ("use the names before RFC 9651", { Writing.former($0.choices) }),
        ("decode into Codable values", { Coding.decode($0.bytes) }),
        ("encode Codable values, and decode them again", { Coding.encode($0.choices) }),
    ]
).run()
