import RawStructuredFieldValues

enum Parsing {
    static func item(_ bytes: [UInt8]) throws -> String {
        var parser = StructuredFieldValueParser(bytes)
        return Described.item(try parser.parseItemFieldValue())
    }

    static func list(_ bytes: [UInt8]) throws -> String {
        var parser = StructuredFieldValueParser(bytes[...])
        return Described.list(try parser.parseListFieldValue())
    }

    static func dictionary(_ bytes: [UInt8]) throws -> String {
        var parser = StructuredFieldValueParser(bytes)
        return Described.dictionary(try parser.parseDictionaryFieldValue())
    }

    static func twice(_ bytes: [UInt8], afterRefusal: Bool) -> String {
        var items = StructuredFieldValueParser(bytes)
        var lists = StructuredFieldValueParser(bytes)
        var maps = StructuredFieldValueParser(bytes)
        return [
            both(afterRefusal) { Described.item(try items.parseItemFieldValue()) },
            both(afterRefusal) { Described.list(try lists.parseListFieldValue()) },
            both(afterRefusal) { Described.dictionary(try maps.parseDictionaryFieldValue()) },
        ].joined(separator: "\n")
    }

    static func both(_ afterRefusal: Bool, _ parse: () throws -> String) -> String {
        do {
            let first = try parse()
            return first + " again " + Described.result(parse)
        } catch {
            return "refused: \(error)" + (afterRefusal ? " again " + Described.result(parse) : "")
        }
    }

    static func again(_ bytes: [UInt8]) throws -> String {
        var serializer = StructuredFieldValueSerializer()
        var found: [String] = []
        var refusal: (any Error)?
        do {
            var parser = StructuredFieldValueParser(bytes)
            let written = try serializer.writeItemFieldValue(parser.parseItemFieldValue())
            found.append("item " + Described.written(written))
            found.append(Described.result { try item(written) })
        } catch { refusal = error }
        do {
            var parser = StructuredFieldValueParser(bytes)
            let written = try serializer.writeListFieldValue(parser.parseListFieldValue())
            found.append("list " + Described.written(written))
            found.append(Described.result { try list(written) })
        } catch { refusal = error }
        do {
            var parser = StructuredFieldValueParser(bytes)
            let written = try serializer.writeDictionaryFieldValue(parser.parseDictionaryFieldValue())
            found.append("dictionary " + Described.written(written))
            found.append(Described.result { try dictionary(written) })
        } catch { refusal = error }
        if found.isEmpty, let refusal { throw refusal }
        return found.joined(separator: "\n")
    }
}
