//
//  Internal+ScalePacket.swift
//  QNScaleCommon
//
//  Created by Abhishek on 17/12/26.
//

import Foundation

extension Internal {
    @frozen public enum ScalePacket: Equatable, Sendable {
        case initInfo(protocolVersion: UInt8, rawPayload: Data)
        case configAck(protocolVersion: UInt8)
        case timeSyncAck(protocolVersion: UInt8, status: UInt8)
        case measurement(Internal.ScaleMeasurement)
        case unknown(opcode: UInt8, rawPayload: Data)
    }
}
