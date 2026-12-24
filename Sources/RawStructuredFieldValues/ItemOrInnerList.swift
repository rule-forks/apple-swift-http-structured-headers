// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftNIO open source project
//
// Copyright (c) 2020 Apple Inc. and the SwiftNIO project authors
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

public enum ItemOrInnerList: Sendable {
    case item(Item)
    case innerList(InnerList)
}

extension ItemOrInnerList: Hashable {}

@available(*, deprecated, renamed: "RFC9651BareItem")
public enum BareItem: Sendable {
    case bool(Bool)

    case integer(Int)

    case decimal(PseudoDecimal)

    case string(String)

    case undecodedByteSequence(String)

    case token(String)
}

@available(*, deprecated)
extension BareItem: ExpressibleByBooleanLiteral {
    public init(booleanLiteral value: Bool) {
        self = .bool(value)
    }
}

@available(*, deprecated)
extension BareItem: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Int) {
        self = .integer(value)
    }
}

@available(*, deprecated)
extension BareItem: ExpressibleByFloatLiteral {
    public init(floatLiteral value: Float64) {
        self = .decimal(.init(floatLiteral: value))
    }
}

@available(*, deprecated)
extension BareItem: ExpressibleByStringLiteral {
    public init(stringLiteral value: StringLiteralType) {
        if value.structuredHeadersIsValidToken {
            self = .token(value)
        } else {
            self = .string(value)
        }
    }
}

@available(*, deprecated)
extension BareItem {
    init(transforming newItem: RFC9651BareItem) throws {
        switch newItem {
        case .bool(let b):
            self = .bool(b)

        case .integer(let i):
            self = .integer(Int(i))

        case .decimal(let d):
            self = .decimal(d)

        case .string(let s):
            self = .string(s)

        case .undecodedByteSequence(let s):
            self = .undecodedByteSequence(s)

        case .token(let t):
            self = .token(t)

        case .date:
            throw StructuredHeaderError.invalidItem

        case .displayString:
            throw StructuredHeaderError.invalidItem
        }
    }
}

@available(*, deprecated)
extension BareItem: Hashable {}

public enum RFC9651BareItem: Sendable {
    case bool(Bool)

    case integer(Int64)

    case decimal(PseudoDecimal)

    case string(String)

    case undecodedByteSequence(String)

    case token(String)

    case date(Int64)

    case displayString(String)
}

extension RFC9651BareItem: ExpressibleByBooleanLiteral {
    public init(booleanLiteral value: Bool) {
        self = .bool(value)
    }
}

extension RFC9651BareItem: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Int64) {
        self = .integer(value)
    }
}

extension RFC9651BareItem: ExpressibleByFloatLiteral {
    public init(floatLiteral value: Float64) {
        self = .decimal(.init(floatLiteral: value))
    }
}

extension RFC9651BareItem: ExpressibleByStringLiteral {
    public init(stringLiteral value: StringLiteralType) {
        if value.structuredHeadersIsValidToken {
            self = .token(value)
        } else {
            self = .string(value)
        }
    }
}

extension RFC9651BareItem {
    @available(*, deprecated)
    init(transforming oldItem: BareItem) throws {
        switch oldItem {
        case .bool(let b):
            self = .bool(b)

        case .integer(let i):
            self = .integer(Int64(i))

        case .decimal(let d):
            self = .decimal(d)

        case .string(let s):
            self = .string(s)

        case .undecodedByteSequence(let s):
            self = .undecodedByteSequence(s)

        case .token(let t):
            self = .token(t)
        }
    }
}

extension RFC9651BareItem: Hashable {}

public struct Item: Sendable {

    public var rfc9651BareItem: RFC9651BareItem

    public var rfc9651Parameters: OrderedMap<String, RFC9651BareItem>

    @available(*, deprecated)
    public init(bareItem: BareItem, parameters: OrderedMap<String, BareItem>) {
        self.rfc9651BareItem = .integer(1)
        self.rfc9651Parameters = OrderedMap()
        self.bareItem = bareItem
        self.parameters = parameters
    }

    public init(bareItem: RFC9651BareItem, parameters: OrderedMap<String, RFC9651BareItem>) {
        self.rfc9651BareItem = bareItem
        self.rfc9651Parameters = parameters
    }
}

extension Item: Hashable {}

public struct BareInnerList: Hashable, Sendable {
    private var items: [Item]

    public init() {
        self.items = []
    }
}

extension BareInnerList: ExpressibleByArrayLiteral {
    public init(arrayLiteral elements: Item...) {
        self.items = elements
    }
}

extension BareInnerList: RandomAccessCollection, MutableCollection {
    public struct Index: Sendable {
        fileprivate var baseIndex: Array<Item>.Index

        init(_ baseIndex: Array<Item>.Index) {
            self.baseIndex = baseIndex
        }
    }

    public var count: Int {
        self.items.count
    }

    public var startIndex: Index {
        Index(self.items.startIndex)
    }

    public var endIndex: Index {
        Index(self.items.endIndex)
    }

    public func index(after i: Index) -> Index {
        Index(self.items.index(after: i.baseIndex))
    }

    public func index(before i: Index) -> Index {
        Index(self.items.index(before: i.baseIndex))
    }

    public func index(_ i: Index, offsetBy offset: Int) -> Index {
        Index(self.items.index(i.baseIndex, offsetBy: offset))
    }

    public subscript(index: Index) -> Item {
        get {
            self.items[index.baseIndex]
        }
        set {
            self.items[index.baseIndex] = newValue
        }
    }
}

extension BareInnerList.Index: Hashable {}

extension BareInnerList.Index: Comparable {
    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.baseIndex < rhs.baseIndex
    }
}

public struct InnerList: Hashable, Sendable {
    public var bareInnerList: BareInnerList

    public var rfc9651Parameters: OrderedMap<String, RFC9651BareItem>

    @available(*, deprecated)
    public init(bareInnerList: BareInnerList, parameters: OrderedMap<String, BareItem>) {
        self.rfc9651Parameters = OrderedMap()
        self.bareInnerList = bareInnerList
        self.parameters = parameters
    }

    public init(bareInnerList: BareInnerList, parameters: OrderedMap<String, RFC9651BareItem>) {
        self.bareInnerList = bareInnerList
        self.rfc9651Parameters = parameters
    }
}

extension String {
    public var structuredHeadersIsValidToken: Bool {
        (try? IETF.RFC.`9651`.Token(self)) != nil
    }
}

private func unwrapped<Value>(_ body: () throws -> Value) -> Value {
    do {
        return try body()
    } catch {
        preconditionFailure("The value has no form in RFC 8941: \(error)")
    }
}

extension Item {
    @available(*, deprecated, renamed: "rfc9651BareItem")
    public var bareItem: BareItem {
        get {
            unwrapped { try .init(transforming: self.rfc9651BareItem) }
        }
        set {
            self.rfc9651BareItem = unwrapped { try .init(transforming: newValue) }
        }
    }

    @available(*, deprecated, renamed: "rfc9651Parameters")
    public var parameters: OrderedMap<String, BareItem> {
        get {
            unwrapped { try self.rfc9651Parameters.mapValues { try .init(transforming: $0) } }
        }
        set {
            self.rfc9651Parameters = unwrapped { try newValue.mapValues { try .init(transforming: $0) } }
        }
    }
}

extension BareInnerList {

    public mutating func append(_ item: Item) {
        self.items.append(item)
    }
}

extension InnerList {

    @available(*, deprecated, renamed: "rfc9651Parameters")
    public var parameters: OrderedMap<String, BareItem> {
        get {
            unwrapped { try self.rfc9651Parameters.mapValues { try .init(transforming: $0) } }
        }
        set {
            self.rfc9651Parameters = unwrapped { try newValue.mapValues { try .init(transforming: $0) } }
        }
    }
}
