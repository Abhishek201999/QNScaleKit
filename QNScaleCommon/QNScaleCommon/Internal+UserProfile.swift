//
//  Internal+UserProfile.swift
//  QNScaleCommon
//
//  Created by Abhishek on 18/12/26.
//

extension Internal {
    @frozen
    public enum BiologicalSex: Equatable, Sendable {
        case male
        case female
    }

    public struct UserProfile: Equatable, Sendable {
        public let heightCm: Double
        public let age: Int
        public let biologicalSex: BiologicalSex

        public init(heightCm: Double, age: Int, biologicalSex: BiologicalSex) {
            self.heightCm = heightCm
            self.age = age
            self.biologicalSex = biologicalSex
        }
    }
}
