//
//  QNBodyComposition.swift
//  QNScaleKit
//
//  Created by Abhishek on 18/12/26.
//

import Foundation
internal import QNScaleCommon

/// Physique classification derived from BMI, body fat percentage, and biological sex.
public enum QNBodyType: String, CaseIterable, Equatable, Sendable {
    case underweight
    case lean
    case muscular
    case standard
    case skinnyFat
    case athletic
    case overweight
    case solidOverweight
    case obese

    init(internalType: Internal.BodyType) {
        switch internalType {
        case .underweight: self = .underweight
        case .lean: self = .lean
        case .muscular: self = .muscular
        case .standard: self = .standard
        case .skinnyFat: self = .skinnyFat
        case .athletic: self = .athletic
        case .overweight: self = .overweight
        case .solidOverweight: self = .solidOverweight
        case .obese: self = .obese
        }
    }

    /// Human-readable label suitable for UI presentation.
    public var displayName: String {
        switch self {
        case .underweight: return "Underweight"
        case .lean: return "Lean"
        case .muscular: return "Muscular"
        case .standard: return "Standard"
        case .skinnyFat: return "Skinny Fat"
        case .athletic: return "Athletic"
        case .overweight: return "Overweight"
        case .solidOverweight: return "Solid"
        case .obese: return "Obese"
        }
    }
}

/// Estimated body composition metrics derived from weight, impedance, and a `QNUserProfile`.
///
/// `bmi` is available whenever weight and height are valid; bioelectrical impedance (BIA) metrics
/// are populated when valid bare-foot resistance data (`resistance1` / `resistance2`) is present
/// on the measurement, and are `nil` otherwise.
public struct QNBodyComposition: Equatable, Sendable {
    /// Body Mass Index (`weightKg / (heightM * heightM)`).
    public let bmi: Double

    /// Estimated total body fat percentage (`%`), or `nil` if impedance is unavailable.
    public let bodyFatPercentage: Double?

    /// Estimated total fat mass paired with its unit, or `nil` if impedance is unavailable.
    public let fatMass: QNWeight?

    /// Estimated fat-free (lean) body mass paired with its unit, or `nil` if impedance is unavailable.
    public let fatFreeMass: QNWeight?

    /// Estimated soft lean muscle mass (`fatFreeMass - boneMass`) paired with its unit, or `nil` if impedance is unavailable.
    public let muscleMass: QNWeight?

    /// Estimated skeletal muscle mass as a percentage of total body weight (`%`), or `nil` if impedance is unavailable.
    public let skeletalMusclePercentage: Double?

    /// Estimated total body water as a percentage of total body weight (`%`), or `nil` if impedance is unavailable.
    public let bodyWaterPercentage: Double?

    /// Estimated bone mineral/matrix mass paired with its unit, or `nil` if impedance is unavailable.
    public let boneMass: QNWeight?

    /// Estimated body protein as a percentage of total body weight (`%`), or `nil` if impedance is unavailable.
    public let proteinPercentage: Double?

    /// Estimated Basal Metabolic Rate in kilocalories per day (`kcal`), or `nil` if impedance is unavailable.
    public let bmrKcal: Int?

    /// Estimated subcutaneous fat as a percentage of total body weight (`%`), or `nil` if impedance is unavailable.
    public let subcutaneousFatPercentage: Double?

    /// Estimated visceral fat rating (1–59 scale), or `nil` if impedance is unavailable.
    public let visceralFat: Int?

    /// Estimated metabolic age in years, or `nil` if impedance is unavailable.
    public let metabolicAge: Int?

    /// Physique classification derived from BMI and body fat percentage, or `nil` if impedance is unavailable.
    public let bodyType: QNBodyType?

    init(internalComposition: Internal.BodyComposition) {
        self.bmi = internalComposition.bmi
        self.bodyFatPercentage = internalComposition.bodyFatPercentage
        self.fatMass = internalComposition.fatMass.map(QNWeight.init(internalWeight:))
        self.fatFreeMass = internalComposition.fatFreeMass.map(QNWeight.init(internalWeight:))
        self.muscleMass = internalComposition.muscleMass.map(QNWeight.init(internalWeight:))
        self.skeletalMusclePercentage = internalComposition.skeletalMusclePercentage
        self.bodyWaterPercentage = internalComposition.bodyWaterPercentage
        self.boneMass = internalComposition.boneMass.map(QNWeight.init(internalWeight:))
        self.proteinPercentage = internalComposition.proteinPercentage
        self.bmrKcal = internalComposition.bmrKcal
        self.subcutaneousFatPercentage = internalComposition.subcutaneousFatPercentage
        self.visceralFat = internalComposition.visceralFat
        self.metabolicAge = internalComposition.metabolicAge
        self.bodyType = internalComposition.bodyType.map(QNBodyType.init(internalType:))
    }

    private init(
        bmi: Double,
        bodyFatPercentage: Double?,
        fatMass: QNWeight?,
        fatFreeMass: QNWeight?,
        muscleMass: QNWeight?,
        skeletalMusclePercentage: Double?,
        bodyWaterPercentage: Double?,
        boneMass: QNWeight?,
        proteinPercentage: Double?,
        bmrKcal: Int?,
        subcutaneousFatPercentage: Double?,
        visceralFat: Int?,
        metabolicAge: Int?,
        bodyType: QNBodyType?
    ) {
        self.bmi = bmi
        self.bodyFatPercentage = bodyFatPercentage
        self.fatMass = fatMass
        self.fatFreeMass = fatFreeMass
        self.muscleMass = muscleMass
        self.skeletalMusclePercentage = skeletalMusclePercentage
        self.bodyWaterPercentage = bodyWaterPercentage
        self.boneMass = boneMass
        self.proteinPercentage = proteinPercentage
        self.bmrKcal = bmrKcal
        self.subcutaneousFatPercentage = subcutaneousFatPercentage
        self.visceralFat = visceralFat
        self.metabolicAge = metabolicAge
        self.bodyType = bodyType
    }

    /// Returns an equivalent body composition breakdown with mass values converted to `targetUnit`.
    public func converted(to targetUnit: QNScaleUnit) -> QNBodyComposition {
        QNBodyComposition(
            bmi: bmi,
            bodyFatPercentage: bodyFatPercentage,
            fatMass: fatMass?.converted(to: targetUnit),
            fatFreeMass: fatFreeMass?.converted(to: targetUnit),
            muscleMass: muscleMass?.converted(to: targetUnit),
            skeletalMusclePercentage: skeletalMusclePercentage,
            bodyWaterPercentage: bodyWaterPercentage,
            boneMass: boneMass?.converted(to: targetUnit),
            proteinPercentage: proteinPercentage,
            bmrKcal: bmrKcal,
            subcutaneousFatPercentage: subcutaneousFatPercentage,
            visceralFat: visceralFat,
            metabolicAge: metabolicAge,
            bodyType: bodyType
        )
    }
}
