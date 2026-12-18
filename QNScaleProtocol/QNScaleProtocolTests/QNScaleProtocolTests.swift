//
//  QNScaleProtocolTests.swift
//  QNScaleProtocolTests
//
//  Created by Abhishek on 18/12/26.
//

import Foundation
import Testing
import QNScaleCommon
@testable import QNScaleProtocol

struct QNScaleProtocolTests {

    @Test func decodeInitInfoPacket() throws {
        let packetBytes = withChecksum([0x12, 0x0B, 0x15, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07])
        let packet = ScaleProtocol.decode(Data(packetBytes))

        #expect(packet == .initInfo(protocolVersion: 0x15, rawPayload: Data([0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07])))
    }

    @Test func decodeConfigAckPacket() throws {
        let packetBytes = withChecksum([0x14, 0x04, 0x15])
        let packet = ScaleProtocol.decode(Data(packetBytes))

        #expect(packet == .configAck(protocolVersion: 0x15))
    }

    @Test func decodeTimeSyncAckPacket() throws {
        let packetBytes = withChecksum([0x21, 0x05, 0x15, 0x00])
        let packet = ScaleProtocol.decode(Data(packetBytes))

        #expect(packet == .timeSyncAck(protocolVersion: 0x15, status: 0x00))
    }

    @Test func decodeUnstableMeasurementPacket() throws {
        // 68.50 kg = 6850 = 0x1AC2, unstable (0x00), no impedance
        let packetBytes = withChecksum([0x10, 0x0B, 0x15, 0x1A, 0xC2, 0x00, 0x00, 0x00, 0x00, 0x00])
        let packet = ScaleProtocol.decode(Data(packetBytes))

        #expect(
            packet == .measurement(
                Internal.ScaleMeasurement(
                    weightKg: 68.50,
                    isStable: false,
                    rawData1: 0,
                    rawData2: 0
                )
            )
        )
    }

    @Test func decodeStableMeasurementPacketWithImpedance() throws {
        // 69.12 kg = 6912 = 0x1B00, stable (0x01), R1 = 621 (0x026D), R2 = 529 (0x0211)
        let packetBytes = withChecksum([0x10, 0x0B, 0x15, 0x1B, 0x00, 0x01, 0x02, 0x6D, 0x02, 0x11])
        let packet = ScaleProtocol.decode(Data(packetBytes))

        #expect(
            packet == .measurement(
                Internal.ScaleMeasurement(
                    weightKg: 69.12,
                    isStable: true,
                    rawData1: 621,
                    rawData2: 529
                )
            )
        )
    }

    @Test func decodeUnknownOpcodePacket() throws {
        let packetBytes = withChecksum([0x99, 0x05, 0xAA, 0xBB])
        let packet = ScaleProtocol.decode(Data(packetBytes))

        #expect(packet == .unknown(opcode: 0x99, rawPayload: Data([0x05, 0xAA, 0xBB])))
    }

    @Test func decodeRejectsMalformedPackets() throws {
        // Too short (< 4 bytes)
        #expect(ScaleProtocol.decode(Data([0x14, 0x03, 0x17])) == nil)

        // Bad checksum
        var badChecksum = withChecksum([0x14, 0x04, 0x15])
        badChecksum[badChecksum.count - 1] &+= 1
        #expect(ScaleProtocol.decode(Data(badChecksum)) == nil)

        // Truncated measurement packet (even with valid checksum)
        let shortMeasurement = withChecksum([0x10, 0x06, 0x15, 0x1B, 0x00])
        #expect(ScaleProtocol.decode(Data(shortMeasurement)) == nil)

        // Truncated timeSyncAck packet (even with valid checksum)
        let shortTimeSyncAck = withChecksum([0x21, 0x04, 0x15])
        #expect(ScaleProtocol.decode(Data(shortTimeSyncAck)) == nil)
    }

    @Test func makeConfigCommandEncodesUnitAndChecksum() throws {
        let kgCommand = [UInt8](ScaleProtocol.makeConfigCommand(protocolVersion: 0x15, unitByte: 0x01))
        #expect(kgCommand == [0x13, 0x09, 0x15, 0x01, 0x10, 0x00, 0x00, 0x00, 0x42])

        let lbCommand = [UInt8](ScaleProtocol.makeConfigCommand(protocolVersion: 0x15, unitByte: 0x02))
        #expect(lbCommand == [0x13, 0x09, 0x15, 0x02, 0x10, 0x00, 0x00, 0x00, 0x43])
    }

    @Test func makeLegacyTimeCommandEncodesLittleEndianTimestamp() throws {
        let command = [UInt8](ScaleProtocol.makeLegacyTimeCommand(timestamp: 0x1234_5678))
        #expect(command == [0x02, 0x78, 0x56, 0x34, 0x12])
    }

    @Test func makeTimeSyncCommandEncodesLittleEndianTimestampAndChecksum() throws {
        let command = [UInt8](ScaleProtocol.makeTimeSyncCommand(protocolVersion: 0x15, timestamp: 0x0102_0304))
        // 0x20 + 0x08 + 0x15 + 0x04 + 0x03 + 0x02 + 0x01 = 0x47
        #expect(command == [0x20, 0x08, 0x15, 0x04, 0x03, 0x02, 0x01, 0x47])
    }

    @Test func scaleTimestampUsesScaleEpochOffsetAndClampsPreEpochDates() throws {
        let targetDate = Date(timeIntervalSince1970: ScaleProtocol.scaleEpochOffsetSeconds + 12_345)
        #expect(ScaleProtocol.scaleTimestamp(for: targetDate) == 12_345)

        let preEpochDate = Date(timeIntervalSince1970: ScaleProtocol.scaleEpochOffsetSeconds - 500)
        #expect(ScaleProtocol.scaleTimestamp(for: preEpochDate) == 0)
    }

    private func withChecksum(_ body: [UInt8]) -> [UInt8] {
        let sum = body.reduce(UInt8(0), &+)
        return body + [sum]
    }
}
