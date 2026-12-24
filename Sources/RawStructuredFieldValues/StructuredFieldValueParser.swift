// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftNIO open source project
//
// Copyright (c) 2020-2021 Apple Inc. and the SwiftNIO project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of SwiftNIO project authors
//
// SPDX-License-Identifier: Apache-2.0
//
// ===----------------------------------------------------------------------===//

// Changed by rule-forks from the original. The changes are in the history of this repository.

import IETF_RFC_9651

public struct StructuredFieldValueParser<BaseData: RandomAccessCollection> where BaseData.Element == UInt8 {
    private var underlyingData: BaseData.SubSequence

    public init(_ data: BaseData) {
        self.underlyingData = data[...]
    }
}

extension StructuredFieldValueParser: Sendable where BaseData: Sendable, BaseData.SubSequence: Sendable {}

extension StructuredFieldValueParser {
    @available(*, deprecated, renamed: "RFC9651BareItem")
    public typealias BareItem = RawStructuredFieldValues.BareItem
    public typealias RFC9651BareItem = RawStructuredFieldValues.RFC9651BareItem
    public typealias Item = RawStructuredFieldValues.Item
    public typealias BareInnerList = RawStructuredFieldValues.BareInnerList
    public typealias InnerList = RawStructuredFieldValues.InnerList
    public typealias ItemOrInnerList = RawStructuredFieldValues.ItemOrInnerList
    public typealias Key = String

    public mutating func parseListFieldValue() throws -> [ItemOrInnerList] {
        try self.parse { scanner in
            var members: [ItemOrInnerList] = []
            try scanner.members(orThrow: .invalidList) { scanner in
                members.append(try scanner.itemOrInnerList())
            }
            return members
        }
    }

    public mutating func parseDictionaryFieldValue() throws -> OrderedMap<Key, ItemOrInnerList> {
        try self.parse { scanner in
            var members = OrderedMap<Key, ItemOrInnerList>()
            try scanner.members(orThrow: .invalidDictionary) { scanner in
                let key = try scanner.key()
                members[key] =
                    scanner.consume(UInt8(ascii: "="))
                    ? try scanner.itemOrInnerList()
                    : .item(Item(bareItem: true, parameters: try scanner.parameters()))
            }
            return members
        }
    }

    public mutating func parseItemFieldValue() throws -> Item {
        try self.parse { scanner in try scanner.item() }
    }

    private mutating func parse<Value>(
        _ body: (inout IETF.RFC.`9651`.Scanner) throws -> Value
    ) throws -> Value {
        var scanner = IETF.RFC.`9651`.Scanner(String(decoding: self.underlyingData, as: UTF8.self))
        let count = scanner.rest.count
        defer { self.underlyingData = self.underlyingData.dropFirst(count - scanner.rest.count) }

        scanner.skipSpaces()
        let value = try body(&scanner)
        scanner.skipSpaces()
        guard scanner.rest.isEmpty else { throw StructuredHeaderError.invalidTrailingBytes }
        return value
    }
}

extension IETF.RFC.`9651`.Scanner {
    fileprivate mutating func consume(_ byte: UInt8) -> Bool {
        guard self.rest.first == byte else { return false }
        self.rest.removeFirst()
        return true
    }

    fileprivate mutating func skipSpaces() {
        self.rest = self.rest.drop { $0 == UInt8(ascii: " ") }
    }

    private mutating func skipWhitespace() {
        self.rest = self.rest.drop { $0 == UInt8(ascii: " ") || $0 == UInt8(ascii: "\t") }
    }

    fileprivate mutating func members(
        orThrow error: StructuredHeaderError,
        _ member: (inout Self) throws -> Void
    ) throws {
        while !self.rest.isEmpty {
            try member(&self)
            self.skipWhitespace()
            guard !self.rest.isEmpty else { return }
            guard self.consume(UInt8(ascii: ",")) else { throw error }
            self.skipWhitespace()
            guard !self.rest.isEmpty else { throw StructuredHeaderError.invalidList }
        }
    }

    fileprivate mutating func itemOrInnerList() throws -> ItemOrInnerList {
        self.rest.first == UInt8(ascii: "(")
            ? .innerList(try self.innerList())
            : .item(try self.item())
    }

    private mutating func innerList() throws -> InnerList {
        self.rest.removeFirst()
        var items = BareInnerList()
        while !self.rest.isEmpty {
            self.skipSpaces()
            if self.consume(UInt8(ascii: ")")) {
                return InnerList(bareInnerList: items, parameters: try self.parameters())
            }
            items.append(try self.item())
            guard self.rest.first == UInt8(ascii: " ") || self.rest.first == UInt8(ascii: ")") else { break }
        }
        throw StructuredHeaderError.invalidInnerList
    }

    fileprivate mutating func item() throws -> Item {
        let bareItem = try self.bareItem()
        return Item(bareItem: bareItem, parameters: try self.parameters())
    }

    fileprivate mutating func parameters() throws -> OrderedMap<String, RFC9651BareItem> {
        var parameters = OrderedMap<String, RFC9651BareItem>()
        while self.consume(UInt8(ascii: ";")) {
            self.skipSpaces()
            let key = try self.key()
            parameters[key] = self.consume(UInt8(ascii: "=")) ? try self.bareItem() : true
        }
        return parameters
    }

    fileprivate mutating func key() throws -> String {
        do {
            return try IETF.RFC.`9651`.Key(&self).text
        } catch {
            throw StructuredHeaderError.invalidKey
        }
    }

    private mutating func bareItem() throws -> RFC9651BareItem {
        if self.consume(UInt8(ascii: ":")) { return try self.undecodedByteSequence() }

        let start = self.rest
        let item: IETF.RFC.`9651`.BareItem
        do {
            item = try .init(&self)
        } catch {
            throw StructuredHeaderError(bareItem: start)
        }

        switch item {
        case .integer(let integer): return .integer(integer.value)

        case .decimal(let decimal):
            let text = start[..<self.rest.startIndex]
            let digits = text.reversed().prefix { $0 != UInt8(ascii: ".") }.count
            return .decimal(PseudoDecimal(decimal, digits: digits))

        case .string(let string): return .string(string.text)
        case .token(let token): return .token(token.text)
        case .byteSequence: throw StructuredHeaderError.invalidByteSequence
        case .boolean(let boolean): return .bool(boolean)
        case .date(let date): return .date(date.seconds.value)
        case .displayString(let text): return .displayString(text)
        }
    }

    private mutating func undecodedByteSequence() throws -> RFC9651BareItem {
        let text = self.rest.prefix { byte in
            switch byte {
            case UInt8(ascii: "A")...UInt8(ascii: "Z"), UInt8(ascii: "a")...UInt8(ascii: "z"),
                UInt8(ascii: "0")...UInt8(ascii: "9"), UInt8(ascii: "+"), UInt8(ascii: "/"), UInt8(ascii: "="):
                true

            default:
                false
            }
        }
        self.rest = self.rest[text.endIndex...]
        guard self.consume(UInt8(ascii: ":")) else { throw StructuredHeaderError.invalidByteSequence }
        return .undecodedByteSequence(String(Substring(text)))
    }
}

extension StructuredHeaderError {
    fileprivate init(bareItem text: Substring.UTF8View) {
        switch text.first {
        case .some(UInt8(ascii: "-")), .some(UInt8(ascii: "0")...UInt8(ascii: "9")):
            self = .invalidIntegerOrDecimal

        case UInt8(ascii: "\""):
            self = .invalidString

        case UInt8(ascii: "?"):
            self = .invalidBoolean

        case UInt8(ascii: "@"):
            let number = text.dropFirst()
            let digits = number.first == UInt8(ascii: "-") ? number.dropFirst() : number
            let hasDigit = digits.first.map { (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) } ?? false
            self = hasDigit ? .invalidDate : .invalidIntegerOrDecimal

        case UInt8(ascii: "%"):
            self = .invalidDisplayString

        default:
            self = .invalidItem
        }
    }
}
