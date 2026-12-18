//
//  QNScaleProtocol.swift
//  QNScaleProtocol
//
//  Created by Abhishek on 11/12/26.
//

import Foundation
import QNScaleCommon

public enum ScaleProtocol {
    private enum Opcode {
        static let legacyTime: UInt8 = 0x02
        static let measurement: UInt8 = 0x10
        static let initInfo: UInt8 = 0x12
        static let config: UInt8 = 0x13
        static let configAck: UInt8 = 0x14
        static let timeSync: UInt8 = 0x20
        static let timeSyncAck: UInt8 = 0x21
    }

    /// Observed WS1Actofit epoch offset relative to Unix epoch (2000-01-01 05:00:00 UTC / local midnight reference).
    public static let scaleEpochOffsetSeconds: TimeInterval = 946_702_800
    public static let defaultProtocolVersion: UInt8 = 0x15

    public static func decode(_ data: Data) -> Internal.ScalePacket? {
        let bytes = [UInt8](data)
        guard bytes.count >= 4 else { return nil }
        guard let expectedChecksum = bytes.last,
              checksum(bytes.dropLast()) == expectedChecksum else {
            return nil
        }

        let opcode = bytes[0]
        switch opcode {
        case Opcode.initInfo:
            let payload = Data(bytes[3 ..< (bytes.count - 1)])
            return .initInfo(protocolVersion: bytes[2], rawPayload: payload)

        case Opcode.configAck:
            return .configAck(protocolVersion: bytes[2])

        case Opcode.timeSyncAck:
            guard bytes.count >= 5 else { return nil }
            return .timeSyncAck(protocolVersion: bytes[2], status: bytes[3])

        case Opcode.measurement:
            guard bytes.count >= 11 else { return nil }
            let rawWeight = readUInt16BigEndian(bytes[3], bytes[4])
            let isStable = bytes[5] == 0x01
            let rawData1 = readUInt16BigEndian(bytes[6], bytes[7])
            let rawData2 = readUInt16BigEndian(bytes[8], bytes[9])
            let measurement = Internal.ScaleMeasurement(
                weightKg: Double(rawWeight) / 100.0,
                isStable: isStable,
                rawData1: rawData1,
                rawData2: rawData2
            )
            return .measurement(measurement)

        default:
            let payload = Data(bytes[1 ..< (bytes.count - 1)])
            return .unknown(opcode: opcode, rawPayload: payload)
        }
    }

    public static func makeConfigCommand(
        protocolVersion: UInt8 = defaultProtocolVersion,
        unitByte: UInt8 = 0x01
    ) -> Data {
        appendChecksum([
            Opcode.config,
            0x09,
            protocolVersion,
            unitByte,
            0x10,
            0x00,
            0x00,
            0x00
        ])
    }

    public static func makeLegacyTimeCommand(timestamp: UInt32) -> Data {
        var bytes: [UInt8] = [Opcode.legacyTime]
        bytes.append(contentsOf: littleEndianBytes(timestamp))
        return Data(bytes)
    }

    public static func makeTimeSyncCommand(
        protocolVersion: UInt8 = defaultProtocolVersion,
        timestamp: UInt32
    ) -> Data {
        var bytes: [UInt8] = [
            Opcode.timeSync,
            0x08,
            protocolVersion
        ]
        bytes.append(contentsOf: littleEndianBytes(timestamp))
        return appendChecksum(bytes)
    }

    public static func scaleTimestamp(for date: Date = Date()) -> UInt32 {
        let elapsed = max(0, date.timeIntervalSince1970 - scaleEpochOffsetSeconds)
        return UInt32(elapsed)
    }

    static func checksum(_ bytes: ArraySlice<UInt8>) -> UInt8 {
        bytes.reduce(0, &+)
    }

    private static func appendChecksum(_ body: [UInt8]) -> Data {
        var frame = body
        frame.append(checksum(body[...]))
        return Data(frame)
    }

    private static func readUInt16BigEndian(_ high: UInt8, _ low: UInt8) -> UInt16 {
        (UInt16(high) << 8) | UInt16(low)
    }

    private static func littleEndianBytes(_ value: UInt32) -> [UInt8] {
        [
            UInt8(value & 0xFF),
            UInt8((value >> 8) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 24) & 0xFF)
        ]
    }
}
