//
//  BodyCompositionCalculatorTests.swift
//  QNScaleCoreTests
//
//  Created by Abhishek on 18/12/26.
//

import Foundation
import Testing
import QNScaleCommon
@testable import QNScaleCore

struct BodyCompositionCalculatorTests {

    @Test func maleBaselineWithDualFrequencyResistanceProducesConsistentMetrics() throws {
        // 152.4 lb (~69.127 kg), 167 cm, age 27, male, R1 = 621, R2 = 529
        let measurement = Internal.ScaleMeasurement(
            weightKg: 69.127,
            isStable: true,
            rawData1: 621,
            rawData2: 529
        )
        let profile = Internal.UserProfile(heightCm: 167.0, age: 27, biologicalSex: .male)

        let composition = try #require(
            BodyCompositionCalculator.calculate(
                measurement: measurement,
                profile: profile,
                unit: .lb
            )
        )

        #expect(abs(composition.bmi - 24.786) < 0.01)

        let bodyFatPct = try #require(composition.bodyFatPercentage)
        #expect((25.0 ... 32.0).contains(bodyFatPct))

        let fatMass = try #require(composition.fatMass)
        let fatFreeMass = try #require(composition.fatFreeMass)
        let muscleMass = try #require(composition.muscleMass)
        let boneMass = try #require(composition.boneMass)

        #expect(fatMass.unit == .lb)
        #expect(fatFreeMass.unit == .lb)
        #expect(muscleMass.unit == .lb)
        #expect(boneMass.unit == .lb)

        let expectedTotalLb = Internal.ScaleUnit.lb.fromKilograms(measurement.weightKg)
        #expect(abs((fatMass.value + fatFreeMass.value) - expectedTotalLb) < 0.001)
        #expect(abs((muscleMass.value + boneMass.value) - fatFreeMass.value) < 0.001)

        #expect(composition.bmrKcal != nil)
        #expect(composition.visceralFat != nil)
        #expect(composition.metabolicAge != nil)
        #expect(composition.bodyType != nil)
    }

    @Test func femaleProfileUsesFemalePredictionEquations() throws {
        let measurement = Internal.ScaleMeasurement(
            weightKg: 60.0,
            isStable: true,
            rawData1: 620,
            rawData2: 540
        )
        let female = Internal.UserProfile(heightCm: 165.0, age: 28, biologicalSex: .female)
        let male = Internal.UserProfile(heightCm: 165.0, age: 28, biologicalSex: .male)

        let femaleComp = try #require(BodyCompositionCalculator.calculate(measurement: measurement, profile: female))
        let maleComp = try #require(BodyCompositionCalculator.calculate(measurement: measurement, profile: male))

        let femaleFat = try #require(femaleComp.bodyFatPercentage)
        let maleFat = try #require(maleComp.bodyFatPercentage)
        #expect(femaleFat > maleFat)
    }

    @Test func calculatorPrefersRawData2AndFallsBackToScaledRawData1() throws {
        let profile = Internal.UserProfile(heightCm: 170.0, age: 30, biologicalSex: .male)

        let withBoth = Internal.ScaleMeasurement(weightKg: 70.0, isStable: true, rawData1: 600, rawData2: 520)
        let withOnlyR2 = Internal.ScaleMeasurement(weightKg: 70.0, isStable: true, rawData1: 0, rawData2: 520)
        let withOnlyR1 = Internal.ScaleMeasurement(weightKg: 70.0, isStable: true, rawData1: 600, rawData2: 0)

        let compBoth = try #require(BodyCompositionCalculator.calculate(measurement: withBoth, profile: profile))
        let compOnlyR2 = try #require(BodyCompositionCalculator.calculate(measurement: withOnlyR2, profile: profile))
        let compOnlyR1 = try #require(BodyCompositionCalculator.calculate(measurement: withOnlyR1, profile: profile))

        // rawData2 (500 kHz) takes precedence over rawData1
        #expect(compBoth.bodyFatPercentage == compOnlyR2.bodyFatPercentage)
        // rawData1 * 0.86 = 516 != 520, so fallback produces a valid slightly different result
        #expect(compOnlyR1.bodyFatPercentage != nil)
        #expect(compOnlyR1.bodyFatPercentage != compBoth.bodyFatPercentage)
    }

    @Test func missingOrOutOfRangeImpedanceReturnsBMIOnly() throws {
        let profile = Internal.UserProfile(heightCm: 175.0, age: 30, biologicalSex: .male)

        let zeroResistance = Internal.ScaleMeasurement(weightKg: 73.5, isStable: true, rawData1: 0, rawData2: 0)
        let tooLowResistance = Internal.ScaleMeasurement(weightKg: 73.5, isStable: true, rawData1: 0, rawData2: 50)
        let tooHighResistance = Internal.ScaleMeasurement(weightKg: 73.5, isStable: true, rawData1: 0, rawData2: 2000)

        for measurement in [zeroResistance, tooLowResistance, tooHighResistance] {
            let result = try #require(BodyCompositionCalculator.calculate(measurement: measurement, profile: profile))
            #expect(abs(result.bmi - 24.0) < 0.01)
            #expect(result.bodyFatPercentage == nil)
            #expect(result.fatMass == nil)
            #expect(result.fatFreeMass == nil)
            #expect(result.muscleMass == nil)
            #expect(result.boneMass == nil)
            #expect(result.bmrKcal == nil)
            #expect(result.visceralFat == nil)
            #expect(result.metabolicAge == nil)
            #expect(result.bodyType == nil)
        }
    }

    @Test func nonPositiveWeightHeightOrAgeReturnsNil() {
        let validMeasurement = Internal.ScaleMeasurement(weightKg: 70.0, isStable: true, rawData1: 600, rawData2: 520)
        let validProfile = Internal.UserProfile(heightCm: 170.0, age: 30, biologicalSex: .male)

        #expect(
            BodyCompositionCalculator.calculate(
                measurement: Internal.ScaleMeasurement(weightKg: 0, isStable: true, rawData1: 600, rawData2: 520),
                profile: validProfile
            ) == nil
        )
        #expect(
            BodyCompositionCalculator.calculate(
                measurement: validMeasurement,
                profile: Internal.UserProfile(heightCm: 0, age: 30, biologicalSex: .male)
            ) == nil
        )
        #expect(
            BodyCompositionCalculator.calculate(
                measurement: validMeasurement,
                profile: Internal.UserProfile(heightCm: 170.0, age: 0, biologicalSex: .male)
            ) == nil
        )
    }
}
