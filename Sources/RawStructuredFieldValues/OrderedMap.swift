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

public struct OrderedMap<Key, Value> where Key: Hashable {
    private var backing: [Entry]

    public init() {
        self.backing = []
    }
}

extension OrderedMap {
    fileprivate struct Entry {
        var key: Key
        var value: Value
    }
}

extension OrderedMap: Sendable where Key: Sendable, Value: Sendable {}

extension OrderedMap.Entry: Sendable where Key: Sendable, Value: Sendable {}

extension OrderedMap: RandomAccessCollection, MutableCollection {
    public struct Index: Sendable {
        fileprivate var baseIndex: Array<(Key, Value)>.Index

        fileprivate init(_ baseIndex: Array<(Key, Value)>.Index) {
            self.baseIndex = baseIndex
        }
    }

    public var startIndex: Index {
        Index(self.backing.startIndex)
    }

    public var endIndex: Index {
        Index(self.backing.endIndex)
    }

    public var count: Int {
        self.backing.count
    }

    public subscript(position: Index) -> (Key, Value) {
        get {
            let element = self.backing[position.baseIndex]
            return (element.key, element.value)
        }
        set {
            self.backing[position.baseIndex] = Entry(key: newValue.0, value: newValue.1)
        }
    }

    public func index(_ i: Index, offsetBy distance: Int) -> Index {
        Index(self.backing.index(i.baseIndex, offsetBy: distance))
    }

    public func index(after i: Index) -> Index {
        self.index(i, offsetBy: 1)
    }

    public func index(before i: Index) -> Index {
        self.index(i, offsetBy: -1)
    }
}

extension OrderedMap.Index: Hashable {}

extension OrderedMap.Index: Comparable {
    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.baseIndex < rhs.baseIndex
    }
}

extension OrderedMap.Index: Strideable {
    public func advanced(by n: Int) -> Self {
        Self(self.baseIndex.advanced(by: n))
    }

    public func distance(to other: Self) -> Int {
        self.baseIndex.distance(to: other.baseIndex)
    }
}

extension OrderedMap: ExpressibleByDictionaryLiteral {
    public init(dictionaryLiteral elements: (Key, Value)...) {
        self.backing = elements.map { Entry(key: $0.0, value: $0.1) }
    }
}

extension OrderedMap: CustomDebugStringConvertible {
    public var debugDescription: String {
        let backingRepresentation = self.backing.map { "\($0.key): \($0.value)" }.joined(separator: ", ")
        return "[\(backingRepresentation)]"
    }
}

extension OrderedMap.Entry: Equatable where Value: Equatable {}
extension OrderedMap: Equatable where Value: Equatable {}
extension OrderedMap.Entry: Hashable where Value: Hashable {}
extension OrderedMap: Hashable where Value: Hashable {}

extension OrderedMap {

    public subscript(key: Key) -> Value? {
        get {
            self.backing.first(where: { $0.key == key }).map { $0.value }
        }
        set {
            if let existing = self.backing.firstIndex(where: { $0.key == key }) {
                if let newValue {
                    self.backing[existing] = Entry(key: key, value: newValue)
                } else {
                    self.backing.remove(at: existing)
                }
            } else if let newValue {
                self.backing.append(Entry(key: key, value: newValue))
            }
        }
    }

    func mapValues<NewValue>(_ body: (Value) throws -> NewValue) rethrows -> OrderedMap<Key, NewValue> {
        var returnValue = OrderedMap<Key, NewValue>()
        returnValue.backing = try self.backing.map { try .init(key: $0.key, value: body($0.value)) }
        return returnValue
    }
}
