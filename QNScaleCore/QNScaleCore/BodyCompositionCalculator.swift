//
//  BodyCompositionCalculator.swift
//  QNScaleCore
//
//  Created by Abhishek on 18/12/26.
//

import Foundation
import QNScaleCommon

public enum BodyCompositionCalculator {
    public static func calculate(
        measurement: Internal.ScaleMeasurement,
        profile: Internal.UserProfile,
        unit: Internal.ScaleUnit = .kg
    ) -> Internal.BodyComposition? {
        let weightKg = measurement.weightKg
        let heightCm = profile.heightCm
        let age = profile.age

        guard weightKg > 0, heightCm > 0, age > 0 else {
            return nil
        }

        let heightM = heightCm / 100.0
        let bmi = weightKg / (heightM * heightM)

        guard let resistance = effectiveResistance(from: measurement) else {
            return Internal.BodyComposition(
                bmi: bmi,
                bodyFatPercentage: nil,
                fatMass: nil,
                fatFreeMass: nil,
                muscleMass: nil,
                skeletalMusclePercentage: nil,
                bodyWaterPercentage: nil,
                boneMass: nil,
                proteinPercentage: nil,
                bmrKcal: nil,
                subcutaneousFatPercentage: nil,
                visceralFat: nil,
                metabolicAge: nil,
                bodyType: nil
            )
        }

        // Chumlea et al. (2002) / Sun et al. (2003) NHANES III fat-free mass equation.
        let rawFatFreeMass: Double
        switch profile.biologicalSex {
        case .male:
            rawFatFreeMass = -10.678
                + 0.652 * ((heightCm * heightCm) / resistance)
                + 0.262 * weightKg
                + 0.015 * resistance
        case .female:
            rawFatFreeMass = -9.529
                + 0.696 * ((heightCm * heightCm) / resistance)
                + 0.168 * weightKg
                + 0.016 * resistance
        }

        let rawBodyFatPct = ((weightKg - rawFatFreeMass) / weightKg) * 100.0
        let bodyFatPct = clamp(rawBodyFatPct, min: 3.0, max: 65.0)
        let fatMassKg = weightKg * (bodyFatPct / 100.0)
        let fatFreeMassKg = weightKg - fatMassKg

        // Four-compartment hydration/mineral/protein split of fat-free mass.
        let waterFraction = profile.biologicalSex == .male ? 0.725 : 0.715
        let boneFraction = profile.biologicalSex == .male ? 0.050 : 0.048
        let proteinFraction = 1.0 - waterFraction - boneFraction

        let bodyWaterPct = (fatFreeMassKg * waterFraction / weightKg) * 100.0
        let boneMassKg = clamp(fatFreeMassKg * boneFraction, min: 0.5, max: 6.0)
        let muscleMassKg = max(0.0, fatFreeMassKg - boneMassKg)
        let proteinPct = (fatFreeMassKg * proteinFraction / weightKg) * 100.0
        let skeletalMusclePct = (muscleMassKg * 0.60 / weightKg) * 100.0

        // Katch-McArdle resting energy expenditure from lean body mass.
        let bmrKcal = max(500, Int((370.0 + 21.6 * fatFreeMassKg).rounded()))

        let subcutaneousFatPct = bodyFatPct * (profile.biologicalSex == .male ? 0.90 : 0.92)

        let visceralOffset = profile.biologicalSex == .male ? 4.8 : 6.3
        let rawVisceral = 0.24 * bodyFatPct + 0.15 * bmi + 0.04 * Double(age) - visceralOffset
        let visceralFat = Int(clamp(rawVisceral.rounded(), min: 1.0, max: 59.0))

        let metabolicAge = estimateMetabolicAge(
            age: age,
            bmi: bmi,
            bodyFatPct: bodyFatPct,
            skeletalMusclePct: skeletalMusclePct,
            sex: profile.biologicalSex
        )

        let bodyType = classifyBodyType(
            bmi: bmi,
            bodyFatPct: bodyFatPct,
            sex: profile.biologicalSex
        )

        return Internal.BodyComposition(
            bmi: bmi,
            bodyFatPercentage: bodyFatPct,
            fatMass: Internal.Weight.kilograms(fatMassKg, unit: unit),
            fatFreeMass: Internal.Weight.kilograms(fatFreeMassKg, unit: unit),
            muscleMass: Internal.Weight.kilograms(muscleMassKg, unit: unit),
            skeletalMusclePercentage: skeletalMusclePct,
            bodyWaterPercentage: bodyWaterPct,
            boneMass: Internal.Weight.kilograms(boneMassKg, unit: unit),
            proteinPercentage: proteinPct,
            bmrKcal: bmrKcal,
            subcutaneousFatPercentage: subcutaneousFatPct,
            visceralFat: visceralFat,
            metabolicAge: metabolicAge,
            bodyType: bodyType
        )
    }

    private static func effectiveResistance(from measurement: Internal.ScaleMeasurement) -> Double? {
        let candidate: Double?
        if measurement.rawData2 > 0 {
            // Prefer 500 kHz resistance (`rawData2`) when available.
            candidate = Double(measurement.rawData2)
        } else if measurement.rawData1 > 0 {
            // Approximate 500 kHz resistance from 50 kHz reading when only rawData1 is reported.
            candidate = Double(measurement.rawData1) * 0.86
        } else {
            candidate = nil
        }

        guard let resistance = candidate, (100.0 ... 1500.0).contains(resistance) else {
            return nil
        }
        return resistance
    }

    private static func estimateMetabolicAge(
        age: Int,
        bmi: Double,
        bodyFatPct: Double,
        skeletalMusclePct: Double,
        sex: Internal.BiologicalSex
    ) -> Int {
        let idealBodyFat = sex == .male ? 21.0 : 28.0
        let idealMuscle = sex == .male ? 43.0 : 36.0
        let delta = ((bodyFatPct - idealBodyFat) * 0.08)
            + ((bmi - 22.5) * 0.15)
            - ((skeletalMusclePct - idealMuscle) * 0.12)
        let estimated = Double(age) + delta
        return Int(clamp(estimated.rounded(), min: 18.0, max: 80.0))
    }

    private static func classifyBodyType(
        bmi: Double,
        bodyFatPct: Double,
        sex: Internal.BiologicalSex
    ) -> Internal.BodyType {
        let lowFatThreshold = sex == .male ? 14.0 : 21.0
        let highFatThreshold = sex == .male ? 23.0 : 33.0
        let obeseFatThreshold = sex == .male ? 28.0 : 38.0

        switch bmi {
        case ..<18.5:
            return bodyFatPct < lowFatThreshold ? .lean : .underweight
        case 18.5..<25.0:
            if bodyFatPct > highFatThreshold {
                return .skinnyFat
            } else if bodyFatPct < lowFatThreshold {
                return .lean
            } else {
                return .standard
            }
        case 25.0..<30.0:
            if bodyFatPct <= lowFatThreshold {
                return .muscular
            } else if bodyFatPct <= highFatThreshold {
                return .athletic
            } else {
                return .overweight
            }
        default:
            if bodyFatPct <= highFatThreshold {
                return .solidOverweight
            } else if bodyFatPct >= obeseFatThreshold {
                return .obese
            } else {
                return .overweight
            }
        }
    }

    private static func clamp(_ value: Double, min minValue: Double, max maxValue: Double) -> Double {
        Swift.max(minValue, Swift.min(maxValue, value))
    }
}
