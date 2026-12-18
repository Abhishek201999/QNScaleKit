//
//  QNUserProfile.swift
//  QNScaleKit
//
//  Created by Abhishek on 18/12/26.
//

import Foundation
internal import QNScaleCommon

/// Biological sex used to select bioelectrical impedance (BIA) prediction equations.
public enum QNBiologicalSex: String, CaseIterable, Equatable, Sendable {
    case male
    case female

    var internalSex: Internal.BiologicalSex {
        switch self {
        case .male: return .male
        case .female: return .female
        }
    }
}

/// User demographic inputs required to estimate body composition from scale weight and impedance.
public struct QNUserProfile: Equatable, Sendable {
    /// User height in centimeters.
    public let heightCm: Double

    /// User age in years.
    public let age: Int

    /// Biological sex used for BIA body composition equations.
    public let biologicalSex: QNBiologicalSex

    var internalProfile: Internal.UserProfile {
        Internal.UserProfile(
            heightCm: heightCm,
            age: age,
            biologicalSex: biologicalSex.internalSex
        )
    }

    /// Creates a user profile using metric height in centimeters.
    /// - Parameters:
    ///   - heightCm: Height in centimeters (must be greater than `0` for valid calculations).
    ///   - age: Age in years (must be greater than `0` for valid calculations).
    ///   - biologicalSex: Biological sex for BIA equations.
    public init(heightCm: Double, age: Int, biologicalSex: QNBiologicalSex) {
        self.heightCm = heightCm
        self.age = age
        self.biologicalSex = biologicalSex
    }

    /// Creates a user profile from imperial feet and inches.
    /// - Parameters:
    ///   - heightFeet: Whole feet component of height.
    ///   - heightInches: Remaining inches component of height.
    ///   - age: Age in years.
    ///   - biologicalSex: Biological sex for BIA equations.
    public init(heightFeet: Int, heightInches: Double, age: Int, biologicalSex: QNBiologicalSex) {
        self.heightCm = (Double(heightFeet) * 12.0 + heightInches) * 2.54
        self.age = age
        self.biologicalSex = biologicalSex
    }
}
