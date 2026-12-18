//
//  Internal+ScaleMeasurement.swift
//  QNScaleCommon
//
//  Created by Abhishek on 17/12/26.
//

extension Internal {
    public struct ScaleMeasurement: Equatable, Sendable {
        public let weightKg: Double
        public let isStable: Bool
        public let rawData1: UInt16
        public let rawData2: UInt16

        public init(
            weightKg: Double,
            isStable: Bool,
            rawData1: UInt16,
            rawData2: UInt16
        ) {
            self.weightKg = weightKg
            self.isStable = isStable
            self.rawData1 = rawData1
            self.rawData2 = rawData2
        }
    }
}
