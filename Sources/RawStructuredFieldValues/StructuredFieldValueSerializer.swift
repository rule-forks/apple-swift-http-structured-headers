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

public struct StructuredFieldValueSerializer: Sendable {
    private var data: [UInt8]

    public init() {
        self.data = []
    }
}

extension StructuredFieldValueSerializer {
    public mutating func writeDictionaryFieldValue(_ root: OrderedMap<String, ItemOrInnerList>) throws -> [UInt8] {
        guard root.count > 0 else {
            return []
        }

        defer {
            self.data.removeAll(keepingCapacity: true)
        }
        try self.serializeADictionary(root)
        return self.data
    }

    public mutating func writeListFieldValue(_ list: [ItemOrInnerList]) throws -> [UInt8] {
        guard list.count > 0 else {
            return []
        }

        defer {
            self.data.removeAll(keepingCapacity: true)
        }
        try self.serializeAList(list)
        return self.data
    }

    public mutating func writeItemFieldValue(_ item: Item) throws -> [UInt8] {
        defer {
            self.data.removeAll(keepingCapacity: true)
        }
        try self.serializeAnItem(item)
        return self.data
    }
}

extension StructuredFieldValueSerializer {
    private mutating func serializeADictionary(_ dictionary: OrderedMap<String, ItemOrInnerList>) throws {
        for (name, value) in dictionary {
            try self.serializeAKey(name)

            if case .item(let item) = value, case .bool(true) = item.rfc9651BareItem {
                try self.serializeParameters(item.rfc9651Parameters)
            } else {
                self.data.append(UInt8(ascii: "="))

                switch value {
                case .innerList(let inner):
                    try self.serializeAnInnerList(inner)

                case .item(let item):
                    try self.serializeAnItem(item)
                }
            }

            self.data.append(UInt8(ascii: ","))
            self.data.append(UInt8(ascii: " "))
        }

        self.data.removeLast(2)
    }

    private mutating func serializeAList(_ list: [ItemOrInnerList]) throws {
        for element in list.dropLast() {
            switch element {
            case .innerList(let innerList):
                try self.serializeAnInnerList(innerList)

            case .item(let item):
                try self.serializeAnItem(item)
            }

            self.data.append(UInt8(ascii: ","))
            self.data.append(UInt8(ascii: " "))
        }

        if let last = list.last {
            switch last {
            case .innerList(let innerList):
                try self.serializeAnInnerList(innerList)

            case .item(let item):
                try self.serializeAnItem(item)
            }
        }
    }

    private mutating func serializeAnInnerList(_ innerList: InnerList) throws {
        self.data.append(UInt8(ascii: "("))

        for item in innerList.bareInnerList.dropLast() {
            try self.serializeAnItem(item)
            self.data.append(UInt8(ascii: " "))
        }

        if let last = innerList.bareInnerList.last {
            try self.serializeAnItem(last)
        }

        self.data.append(UInt8(ascii: ")"))

        try self.serializeParameters(innerList.rfc9651Parameters)
    }

    private mutating func serializeAnItem(_ item: Item) throws {
        try self.serializeABareItem(item.rfc9651BareItem)
        try self.serializeParameters(item.rfc9651Parameters)
    }

    private mutating func serializeParameters(_ parameters: OrderedMap<String, RFC9651BareItem>) throws {
        for (key, value) in parameters {
            self.data.append(UInt8(ascii: ";"))
            try self.serializeAKey(key)

            if case .bool(true) = value {
                continue
            }

            self.data.append(UInt8(ascii: "="))
            try self.serializeABareItem(value)
        }
    }

    private mutating func serializeAKey(_ key: String) throws {
        guard !key.isEmpty else { return }
        do {
            self.data.append(contentsOf: try IETF.RFC.`9651`.Key(key).text.utf8)
        } catch {
            throw StructuredHeaderError.invalidKey
        }
    }

    private mutating func serializeABareItem(_ item: RFC9651BareItem) throws {
        switch item {
        case .undecodedByteSequence(let text):
            self.data.append(UInt8(ascii: ":"))
            self.data.append(contentsOf: text.utf8)
            self.data.append(UInt8(ascii: ":"))

        case .integer(let integer):
            try self.serialize(orThrow: .invalidIntegerOrDecimal, .integer(try .init(integer)))

        case .decimal(let decimal):
            self.data.append(contentsOf: String(decimal).utf8)

        case .string(let string):
            try self.serialize(orThrow: .invalidString, .string(try .init(string)))

        case .token(let token):
            try self.serialize(orThrow: .invalidToken, .token(try .init(token)))

        case .bool(let bool):
            try self.serialize(orThrow: .invalidBoolean, .boolean(bool))

        case .date(let date):
            try self.serialize(orThrow: .invalidDate, .date(.init(seconds: try .init(date))))

        case .displayString(let text):
            try self.serialize(orThrow: .invalidDisplayString, .displayString(text))
        }
    }

    private mutating func serialize(
        orThrow failure: StructuredHeaderError,
        _ item: @autoclosure () throws -> IETF.RFC.`9651`.BareItem
    ) throws {
        let value: IETF.RFC.`9651`.BareItem
        do {
            value = try item()
        } catch {
            throw failure
        }
        self.data.append(contentsOf: IETF.RFC.`9651`.Item(value).text.utf8)
    }
}
