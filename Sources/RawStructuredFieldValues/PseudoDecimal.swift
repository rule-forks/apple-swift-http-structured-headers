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

public struct PseudoDecimal: Hashable, Sendable {
    private var _mantissa: Int64

    private var _exponent: Int8

    public init(mantissa: Int, exponent: Int) {
        self._mantissa = Int64(mantissa)
        self._exponent = Int8(exponent)
        Self.fatalValidate(mantissa: self._mantissa, exponent: self._exponent)
    }

    init(_ decimal: IETF.RFC.`9651`.Decimal, digits: Int) {
        var mantissa = decimal.thousandths
        for _ in digits..<3 { mantissa /= 10 }
        self._mantissa = mantissa
        self._exponent = Int8(-digits)
    }
}

extension PseudoDecimal: ExpressibleByFloatLiteral {
    public init(_ value: Double) throws {
        var multiplied = value * 1000
        multiplied.round(.toNearestOrEven)
        guard let mantissa = Int64(exactly: multiplied) else {
            preconditionFailure("Invalid value for structured header decimal: \(value)")
        }
        self._mantissa = mantissa
        self._exponent = -3
        try Self.validate(mantissa: self._mantissa, exponent: self._exponent)
    }

    public init(floatLiteral value: Double) {
        do {
            try self.init(value)
        } catch {
            preconditionFailure("Invalid value for structured header decimal: \(value)")
        }
    }
}

extension String {
    public init(_ decimal: PseudoDecimal) {
        self = IETF.RFC.`9651`.Item(.decimal(decimal.decimal)).text
    }
}

extension Double {
    public init(_ pseudoDecimal: PseudoDecimal) {
        self = pseudoDecimal.decimal.double
    }
}

extension PseudoDecimal {

    public var mantissa: Int64 {
        get {
            self._mantissa
        }
        set {
            Self.fatalValidate(mantissa: newValue, exponent: self._exponent)
            self._mantissa = newValue
        }
    }

    public var exponent: Int8 {
        get {
            self._exponent
        }
        set {
            Self.fatalValidate(mantissa: self._mantissa, exponent: newValue)
            self._exponent = newValue
        }
    }

    fileprivate var decimal: IETF.RFC.`9651`.Decimal {
        var thousandths = self._mantissa
        for _ in -3..<self._exponent { thousandths *= 10 }
        do {
            return try .init(thousandths: thousandths)
        } catch {
            preconditionFailure("Invalid value for structured header decimal: \(self)")
        }
    }

    private static func validate(mantissa: Int64, exponent: Int8) throws {
        switch exponent {
        case 0 where mantissa.magnitude <= 999_999_999_999,
            -1 where mantissa.magnitude <= 9_999_999_999_999,
            -2 where mantissa.magnitude <= 99_999_999_999_999,
            -3 where mantissa.magnitude <= 999_999_999_999_999:
            ()

        default:
            throw StructuredHeaderError.invalidIntegerOrDecimal
        }
    }

    private static func fatalValidate(mantissa: Int64, exponent: Int8) {
        do {
            try Self.validate(mantissa: mantissa, exponent: exponent)
        } catch {
            preconditionFailure(
                "Invalid value for structured header decimal: mantissa \(mantissa) exponent \(exponent)"
            )
        }
    }
}
