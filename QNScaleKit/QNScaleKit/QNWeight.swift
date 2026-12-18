//
//  QNWeight.swift
//  QNScaleKit
//
//  Created by Abhishek on 18/12/26.
//

import Foundation
internal import QNScaleCommon

/// A weight or mass measurement paired with its unit.
public struct QNWeight: Equatable, Sendable {
    /// Numeric value expressed in `unit`.
    public let value: Double

    /// Unit associated with `value`.
    public let unit: QNScaleUnit

    /// Creates a weight value paired with a unit.
    init(value: Double, unit: QNScaleUnit) {
        self.value = value
        self.unit = unit
    }

    init(internalWeight: Internal.Weight) {
        self.value = internalWeight.value
        self.unit = QNScaleUnit(internalUnit: internalWeight.unit)
    }

    var internalWeight: Internal.Weight {
        Internal.Weight(value: value, unit: unit.internalUnit)
    }

    /// Returns this weight converted to `targetUnit`.
    public func converted(to targetUnit: QNScaleUnit) -> QNWeight {
        guard targetUnit != unit else { return self }
        return QNWeight(internalWeight: internalWeight.converted(to: targetUnit.internalUnit))
    }

    /// Returns a formatted string representation such as `"69.20 kg"` or `"152.6 lb"`.
    public func formatted() -> String {
        let precision = unit == .kg ? "%.2f" : "%.1f"
        return String(format: "\(precision) \(unit.symbol)", value)
    }
}
