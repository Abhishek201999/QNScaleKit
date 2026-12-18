//
//  QNScaleMeasurement.swift
//  QNScaleKit
//
//  Created by Abhishek on 15/12/26.
//

import Foundation
internal import QNScaleCommon
internal import QNScaleCore

/// A weight and bioelectrical impedance measurement emitted by a connected smart scale.
public struct QNScaleMeasurement: Equatable, Sendable {
    /// Measured weight paired with the unit configured on the scale.
    public let weight: QNWeight

    /// Indicates whether the scale has finished stabilizing the measurement.
    public let isStable: Bool

    /// Primary raw bioelectrical resistance reading reported by the scale,
    /// or `nil` when unavailable (such as during stabilization or without bare-foot contact).
    public let resistance1: Int?

    /// Secondary raw bioelectrical resistance reading reported by the scale,
    /// or `nil` when unavailable (such as during stabilization or without bare-foot contact).
    public let resistance2: Int?

    private let weightKg: Double

    /// Creates a scale measurement manually (useful for previews and testing).
    init(
        weight: QNWeight,
        isStable: Bool,
        resistance1: Int? = nil,
        resistance2: Int? = nil
    ) {
        self.weight = weight
        self.isStable = isStable
        self.resistance1 = resistance1
        self.resistance2 = resistance2
        self.weightKg = weight.internalWeight.kilograms
    }

    init(internalMeasurement: Internal.ScaleMeasurement, unit: Internal.ScaleUnit) {
        self.weightKg = internalMeasurement.weightKg
        self.weight = QNWeight(
            internalWeight: Internal.Weight.kilograms(internalMeasurement.weightKg, unit: unit)
        )
        self.isStable = internalMeasurement.isStable
        self.resistance1 = internalMeasurement.rawData1 > 0 ? Int(internalMeasurement.rawData1) : nil
        self.resistance2 = internalMeasurement.rawData2 > 0 ? Int(internalMeasurement.rawData2) : nil
    }

    private init(
        weightKg: Double,
        unit: QNScaleUnit,
        isStable: Bool,
        resistance1: Int?,
        resistance2: Int?
    ) {
        self.weightKg = weightKg
        self.weight = QNWeight(
            internalWeight: Internal.Weight.kilograms(weightKg, unit: unit.internalUnit)
        )
        self.isStable = isStable
        self.resistance1 = resistance1
        self.resistance2 = resistance2
    }

    /// Returns an equivalent measurement with `weight` converted to `targetUnit`.
    public func converted(to targetUnit: QNScaleUnit) -> QNScaleMeasurement {
        guard targetUnit != weight.unit else { return self }
        return QNScaleMeasurement(
            weightKg: weightKg,
            unit: targetUnit,
            isStable: isStable,
            resistance1: resistance1,
            resistance2: resistance2
        )
    }

    /// Estimates body composition metrics for a given user profile using `weight.unit`.
    ///
    /// - Parameter profile: User height, age, and biological sex.
    /// - Returns: Estimated metrics (with impedance-derived values populated when bare-foot resistance
    ///   is present), or `nil` when weight or profile dimensions are non-positive.
    public func bodyComposition(for profile: QNUserProfile) -> QNBodyComposition? {
        let internalMeasurement = Internal.ScaleMeasurement(
            weightKg: weightKg,
            isStable: isStable,
            rawData1: UInt16(clamping: max(0, resistance1 ?? 0)),
            rawData2: UInt16(clamping: max(0, resistance2 ?? 0))
        )
        return BodyCompositionCalculator
            .calculate(
                measurement: internalMeasurement,
                profile: profile.internalProfile,
                unit: weight.unit.internalUnit
            )
            .map(QNBodyComposition.init(internalComposition:))
    }
}
