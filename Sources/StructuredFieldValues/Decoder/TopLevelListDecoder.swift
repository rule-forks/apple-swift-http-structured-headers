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

struct TopLevelListDecoder<BaseData: RandomAccessCollection> where BaseData.Element == UInt8 {
    private var list: [ItemOrInnerList]

    private var currentOffset: Int

    private var decoder: _StructuredFieldDecoder<BaseData>

    init(_ list: [ItemOrInnerList], decoder: _StructuredFieldDecoder<BaseData>) {
        self.list = list
        self.currentOffset = 0
        self.decoder = decoder
    }
}

extension TopLevelListDecoder: UnkeyedDecodingContainer {
    var codingPath: [any CodingKey] {
        self.decoder.codingPath
    }

    var count: Int? {
        self.list.count
    }

    var isAtEnd: Bool {
        self.currentOffset == self.list.count
    }

    var currentIndex: Int {
        self.currentOffset
    }

    mutating func decodeNil() throws -> Bool {
        false
    }

    mutating func decode<T>(_ type: T.Type) throws -> T where T: Decodable {
        guard !self.isAtEnd else {
            throw StructuredHeaderError.indexOutOfRange
        }

        let codingKey = _StructuredHeaderCodingKey(intValue: self.currentOffset)
        defer {
            self.currentOffset += 1
        }

        try self.decoder.push(codingKey)
        defer {
            self.decoder.pop()
        }

        return try self.decoder.decode(type)
    }

    mutating func nestedContainer<NestedKey>(keyedBy type: NestedKey.Type) throws -> KeyedDecodingContainer<NestedKey>
    where NestedKey: CodingKey {
        guard !self.isAtEnd else {
            throw StructuredHeaderError.indexOutOfRange
        }

        let codingKey = _StructuredHeaderCodingKey(intValue: self.currentOffset)
        defer {
            self.currentOffset += 1
        }

        try self.decoder.push(codingKey)
        defer {
            self.decoder.pop()
        }
        return try self.decoder.container(keyedBy: type)
    }

    mutating func nestedUnkeyedContainer() throws -> any UnkeyedDecodingContainer {
        guard !self.isAtEnd else {
            throw StructuredHeaderError.indexOutOfRange
        }

        let codingKey = _StructuredHeaderCodingKey(intValue: self.currentOffset)
        defer {
            self.currentOffset += 1
        }

        try self.decoder.push(codingKey)
        defer {
            self.decoder.pop()
        }
        return try self.decoder.unkeyedContainer()
    }

    mutating func superDecoder() throws -> any Decoder {
        throw StructuredHeaderError.invalidTypeForItem
    }
}
