//
//  Internal+BodyComposition.swift
//  QNScaleCommon
//
//  Created by Abhishek on 18/12/26.
//

extension Internal {
    @frozen
    public enum BodyType: Equatable, Sendable {
        case underweight
        case lean
        case muscular
        case standard
        case skinnyFat
        case athletic
        case overweight
        case solidOverweight
        case obese
    }

    public struct BodyComposition: Equatable, Sendable {
        public let bmi: Double
        public let bodyFatPercentage: Double?
        public let fatMass: Weight?
        public let fatFreeMass: Weight?
        public let muscleMass: Weight?
        public let skeletalMusclePercentage: Double?
        public let bodyWaterPercentage: Double?
        public let boneMass: Weight?
        public let proteinPercentage: Double?
        public let bmrKcal: Int?
        public let subcutaneousFatPercentage: Double?
        public let visceralFat: Int?
        public let metabolicAge: Int?
        public let bodyType: BodyType?

        public init(
            bmi: Double,
            bodyFatPercentage: Double?,
            fatMass: Weight?,
            fatFreeMass: Weight?,
            muscleMass: Weight?,
            skeletalMusclePercentage: Double?,
            bodyWaterPercentage: Double?,
            boneMass: Weight?,
            proteinPercentage: Double?,
            bmrKcal: Int?,
            subcutaneousFatPercentage: Double?,
            visceralFat: Int?,
            metabolicAge: Int?,
            bodyType: BodyType?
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
    }
}
