//
//  QNScaleKitTests.swift
//  QNScaleKitTests
//
//  Created by Abhishek on 18/12/26.
//

import Foundation
import Testing
@testable import QNScaleKit

struct QNScaleKitTests {

    @Test func scaleUnitSymbols() {
        #expect(QNScaleUnit.kg.symbol == "kg")
        #expect(QNScaleUnit.lb.symbol == "lb")
    }

    @Test func weightConversionAndFormatting() {
        let weightKg = QNWeight(value: 69.20, unit: .kg)
        #expect(weightKg.formatted() == "69.20 kg")
        #expect(weightKg.converted(to: .kg) == weightKg)

        let weightLb = weightKg.converted(to: .lb)
        #expect(weightLb.unit == .lb)
        #expect(abs(weightLb.value - 152.5598854) < 0.001)
        #expect(weightLb.formatted() == "152.6 lb")

        let roundTrippedKg = weightLb.converted(to: .kg)
        #expect(abs(roundTrippedKg.value - 69.20) < 0.0001)
    }

    @Test func userProfileFeetAndInchesInitializesCentimeters() {
        let profile = QNUserProfile(heightFeet: 5, heightInches: 6, age: 27, biologicalSex: .male)
        // (5 * 12 + 6) * 2.54 = 167.64 cm
        #expect(abs(profile.heightCm - 167.64) < 0.001)
        #expect(profile.age == 27)
        #expect(profile.biologicalSex == .male)
    }

    @Test func measurementConversionPreservesCanonicalWeightAndBodyComposition() throws {
        let profile = QNUserProfile(heightCm: 167.0, age: 27, biologicalSex: .male)
        let measurementKg = QNScaleMeasurement(
            weight: QNWeight(value: 69.12, unit: .kg),
            isStable: true,
            resistance1: 621,
            resistance2: 529
        )

        let measurementLb = measurementKg.converted(to: .lb)
        #expect(measurementLb.weight.unit == .lb)
        #expect(measurementLb.isStable == true)
        #expect(measurementLb.resistance1 == 621)
        #expect(measurementLb.resistance2 == 529)

        let compKg = try #require(measurementKg.bodyComposition(for: profile))
        let compLb = try #require(measurementLb.bodyComposition(for: profile))

        #expect(abs(compKg.bmi - compLb.bmi) < 1e-9)
        #expect(compKg.bodyFatPercentage == compLb.bodyFatPercentage)
        #expect(compKg.bmrKcal == compLb.bmrKcal)
        #expect(compKg.visceralFat == compLb.visceralFat)
        #expect(compKg.metabolicAge == compLb.metabolicAge)
        #expect(compKg.bodyType == compLb.bodyType)

        #expect(compKg.fatMass?.unit == .kg)
        #expect(compLb.fatMass?.unit == .lb)

        let convertedFromKg = compKg.converted(to: .lb)
        let kgFatInLb = try #require(convertedFromKg.fatMass?.value)
        let lbFat = try #require(compLb.fatMass?.value)
        #expect(abs(kgFatInLb - lbFat) < 1e-9)

        let kgMuscleInLb = try #require(convertedFromKg.muscleMass?.value)
        let lbMuscle = try #require(compLb.muscleMass?.value)
        #expect(abs(kgMuscleInLb - lbMuscle) < 1e-9)
    }

    @Test func measurementWithoutImpedanceReturnsBMIOnlyComposition() throws {
        let profile = QNUserProfile(heightCm: 175.0, age: 30, biologicalSex: .male)
        let measurement = QNScaleMeasurement(
            weight: QNWeight(value: 73.5, unit: .kg),
            isStable: false,
            resistance1: nil,
            resistance2: nil
        )

        let composition = try #require(measurement.bodyComposition(for: profile))
        #expect(abs(composition.bmi - 24.0) < 0.01)
        #expect(composition.bodyFatPercentage == nil)
        #expect(composition.fatMass == nil)
        #expect(composition.bodyType == nil)
    }
}
