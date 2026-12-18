//
//  Internal+Weight.swift
//  QNScaleCommon
//
//  Created by Abhishek on 18/12/26.
//

extension Internal {
    public struct Weight: Equatable, Sendable {
        public let value: Double
        public let unit: ScaleUnit

        public init(value: Double, unit: ScaleUnit) {
            self.value = value
            self.unit = unit
        }

        public static func kilograms(_ kg: Double, unit: ScaleUnit = .kg) -> Weight {
            Weight(value: unit.fromKilograms(kg), unit: unit)
        }

        public var kilograms: Double {
            unit.toKilograms(value)
        }

        public func converted(to targetUnit: ScaleUnit) -> Weight {
            guard targetUnit != unit else { return self }
            return Weight(value: targetUnit.fromKilograms(kilograms), unit: targetUnit)
        }
    }
}
