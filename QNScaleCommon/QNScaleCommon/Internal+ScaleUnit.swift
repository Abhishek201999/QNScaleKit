//
//  Internal+ScaleUnit.swift
//  QNScaleCommon
//
//  Created by Abhishek on 18/12/26.
//

extension Internal {
    @frozen
    public enum ScaleUnit: UInt8, Equatable, Sendable {
        case kg = 0x01
        case lb = 0x02

        public static let poundsPerKilogram = 2.20462262185

        public func fromKilograms(_ kg: Double) -> Double {
            switch self {
            case .kg:
                return kg
            case .lb:
                return kg * Self.poundsPerKilogram
            }
        }

        public func toKilograms(_ value: Double) -> Double {
            switch self {
            case .kg:
                return value
            case .lb:
                return value / Self.poundsPerKilogram
            }
        }
    }
}
