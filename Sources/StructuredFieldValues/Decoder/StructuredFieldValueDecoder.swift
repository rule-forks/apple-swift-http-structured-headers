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

import Foundation
import RawStructuredFieldValues

public struct StructuredFieldValueDecoder: Sendable {
    public var keyDecodingStrategy: KeyDecodingStrategy?

    public init() {}
}

extension StructuredFieldValueDecoder {
    public struct KeyDecodingStrategy: Hashable, Sendable {
        fileprivate enum Base: Hashable {
            case lowercase
        }

        fileprivate var base: Base

        public static let lowercase = KeyDecodingStrategy(base: .lowercase)
    }
}

extension StructuredFieldValueDecoder {
    public func decode<StructuredField: StructuredFieldValue, BaseData: RandomAccessCollection>(
        _ type: StructuredField.Type = StructuredField.self,
        from data: BaseData
    ) throws -> StructuredField where BaseData.Element == UInt8 {
        switch StructuredField.structuredFieldType {
        case .item:
            return try self.decodeItemField(from: data)

        case .list:
            return try self.decodeListField(from: data)

        case .dictionary:
            return try self.decodeDictionaryField(from: data)
        }
    }

    private func decodeDictionaryField<StructuredField: Decodable, BaseData: RandomAccessCollection>(
        _ type: StructuredField.Type = StructuredField.self,
        from data: BaseData
    ) throws -> StructuredField where BaseData.Element == UInt8 {
        let parser = StructuredFieldValueParser(data)
        let decoder = _StructuredFieldDecoder(parser, keyDecodingStrategy: self.keyDecodingStrategy)
        try decoder.parseDictionaryField()
        return try type.init(from: decoder)
    }

    private func decodeListField<StructuredField: Decodable, BaseData: RandomAccessCollection>(
        _ type: StructuredField.Type = StructuredField.self,
        from data: BaseData
    ) throws -> StructuredField where BaseData.Element == UInt8 {
        let parser = StructuredFieldValueParser(data)
        let decoder = _StructuredFieldDecoder(parser, keyDecodingStrategy: self.keyDecodingStrategy)
        try decoder.parseListField()
        return try type.init(from: decoder)
    }

    private func decodeItemField<StructuredField: Decodable, BaseData: RandomAccessCollection>(
        _ type: StructuredField.Type = StructuredField.self,
        from data: BaseData
    ) throws -> StructuredField where BaseData.Element == UInt8 {
        let parser = StructuredFieldValueParser(data)
        let decoder = _StructuredFieldDecoder(parser, keyDecodingStrategy: self.keyDecodingStrategy)
        try decoder.parseItemField()

        return try decoder.decode(type)
    }
}

class _StructuredFieldDecoder<BaseData: RandomAccessCollection> where BaseData.Element == UInt8 {
    private var parser: StructuredFieldValueParser<BaseData>

    private var _codingStack: [CodingStackEntry]

    var keyDecodingStrategy: StructuredFieldValueDecoder.KeyDecodingStrategy?

    init(
        _ parser: StructuredFieldValueParser<BaseData>,
        keyDecodingStrategy: StructuredFieldValueDecoder.KeyDecodingStrategy?
    ) {
        self.parser = parser
        self._codingStack = []
        self.keyDecodingStrategy = keyDecodingStrategy
    }
}

extension _StructuredFieldDecoder: Decoder {
    var codingPath: [any CodingKey] {
        self._codingStack.map { $0.key as any CodingKey }
    }

    var userInfo: [CodingUserInfoKey: Any] {
        [:]
    }

    func push(_ codingKey: _StructuredHeaderCodingKey) throws {
        let nextElement = try self.currentElement.innerElement(for: codingKey)
        self._codingStack.append(CodingStackEntry(key: codingKey, element: nextElement))
    }

    func pop() {
        self._codingStack.removeLast()
    }

    func decode<T: Decodable>(_ type: T.Type) throws -> T {
        switch type {
        case is Data.Type, is Decimal.Type, is Date.Type, is DisplayString.Type:
            return try self.singleValueContainer().decode(type)

        default:
            return try type.init(from: self)
        }
    }

    func container<Key>(keyedBy type: Key.Type) throws -> KeyedDecodingContainer<Key> where Key: CodingKey {
        switch self.currentElement {
        case .dictionary(let dictionary):
            return KeyedDecodingContainer(DictionaryKeyedContainer(dictionary, decoder: self))

        case .item(let item):
            return KeyedDecodingContainer(KeyedItemDecoder(item, decoder: self))

        case .list(let list):
            return KeyedDecodingContainer(KeyedTopLevelListDecoder(list, decoder: self))

        case .innerList(let innerList):
            return KeyedDecodingContainer(KeyedInnerListDecoder(innerList, decoder: self))

        case .parameters(let parameters):
            return KeyedDecodingContainer(ParametersDecoder(parameters, decoder: self))

        case .bareItem, .bareInnerList:
            throw StructuredHeaderError.invalidTypeForItem
        }
    }

    func unkeyedContainer() throws -> any UnkeyedDecodingContainer {
        switch self.currentElement {
        case .list(let items):
            return TopLevelListDecoder(items, decoder: self)

        case .innerList(let innerList):
            return BareInnerListDecoder(innerList.bareInnerList, decoder: self)

        case .bareInnerList(let bareInnerList):
            return BareInnerListDecoder(bareInnerList, decoder: self)

        case .dictionary, .item, .bareItem, .parameters:
            throw StructuredHeaderError.invalidTypeForItem
        }
    }

    func singleValueContainer() throws -> any SingleValueDecodingContainer {
        switch self.currentElement {
        case .item(let item):
            return BareItemDecoder(item.rfc9651BareItem, codingPath: self._codingStack.map { $0.key })

        case .bareItem(let bareItem):
            return BareItemDecoder(bareItem, codingPath: self._codingStack.map { $0.key })

        case .dictionary, .list, .innerList, .bareInnerList, .parameters:
            throw StructuredHeaderError.invalidTypeForItem
        }
    }

    func parseDictionaryField() throws {
        precondition(self._codingStack.isEmpty)
        let parsed = try self.parser.parseDictionaryFieldValue()

        self._codingStack.append(CodingStackEntry(key: .init(stringValue: ""), element: .dictionary(parsed)))
    }

    func parseListField() throws {
        precondition(self._codingStack.isEmpty)
        let parsed = try self.parser.parseListFieldValue()

        self._codingStack.append(CodingStackEntry(key: .init(stringValue: ""), element: .list(parsed)))
    }

    func parseItemField() throws {
        precondition(self._codingStack.isEmpty)
        let parsed = try self.parser.parseItemFieldValue()

        self._codingStack.append(CodingStackEntry(key: .init(stringValue: ""), element: .item(parsed)))
    }
}

extension _StructuredFieldDecoder {
    fileprivate enum Element {
        case dictionary(OrderedMap<String, ItemOrInnerList>)
        case list([ItemOrInnerList])
        case item(Item)
        case innerList(InnerList)
        case bareItem(RFC9651BareItem)
        case bareInnerList(BareInnerList)
        case parameters(OrderedMap<String, RFC9651BareItem>)

        func innerElement(for key: _StructuredHeaderCodingKey) throws -> Element {
            switch self {
            case .dictionary(let dictionary):
                guard let element = dictionary.first(where: { $0.0 == key.stringValue }) else {
                    throw StructuredHeaderError.invalidTypeForItem
                }
                switch element.1 {
                case .item(let item):
                    return .item(item)

                case .innerList(let innerList):
                    return .innerList(innerList)
                }

            case .list(let list):
                if let offset = key.intValue {
                    guard offset < list.count else {
                        throw StructuredHeaderError.invalidTypeForItem
                    }
                    let index = list.index(list.startIndex, offsetBy: offset)
                    switch list[index] {
                    case .item(let item):
                        return .item(item)

                    case .innerList(let innerList):
                        return .innerList(innerList)
                    }
                } else if key.stringValue == "items" {
                    return .list(list)
                } else {
                    throw StructuredHeaderError.invalidTypeForItem
                }

            case .item(let item):
                switch key.stringValue {
                case "item":
                    return .bareItem(item.rfc9651BareItem)

                case "parameters":
                    return .parameters(item.rfc9651Parameters)

                default:
                    throw StructuredHeaderError.invalidTypeForItem
                }

            case .innerList(let innerList):
                if key.intValue != nil {
                    return try Element.bareInnerList(innerList.bareInnerList).innerElement(for: key)
                }

                switch key.stringValue {
                case "items":
                    return .bareInnerList(innerList.bareInnerList)

                case "parameters":
                    return .parameters(innerList.rfc9651Parameters)

                default:
                    throw StructuredHeaderError.invalidTypeForItem
                }

            case .bareItem:
                throw StructuredHeaderError.invalidTypeForItem

            case .bareInnerList(let innerList):
                guard let offset = key.intValue, offset < innerList.count else {
                    throw StructuredHeaderError.invalidTypeForItem
                }
                let index = innerList.index(innerList.startIndex, offsetBy: offset)
                return .item(innerList[index])

            case .parameters(let params):
                guard let element = params.first(where: { $0.0 == key.stringValue }) else {
                    throw StructuredHeaderError.invalidTypeForItem
                }
                return .bareItem(element.1)
            }
        }
    }
}

extension _StructuredFieldDecoder {
    private struct CodingStackEntry {
        var key: _StructuredHeaderCodingKey
        var element: Element
    }

    private var currentElement: Element {
        guard let entry = self._codingStack.last else {
            preconditionFailure("The base element is parsed before a container is asked for")
        }
        return entry.element
    }
}
