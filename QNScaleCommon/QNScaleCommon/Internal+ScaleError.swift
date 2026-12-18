//
//  Internal+ScaleError.swift
//  QNScaleCommon
//
//  Created by Abhishek on 15/12/26.
//

extension Internal {
    @frozen public enum ScaleError: Error, Equatable, Sendable {
        case bluetoothPoweredOff
        case bluetoothUnauthorized
        case bluetoothUnsupported
        case scanAlreadyInProgress
        case deviceNotFound
        case connectionAlreadyInProgress
        case connectionFailed
        case serviceNotFound
        case characteristicNotFound
        case notificationEnabledFailed
        case unexpectedDisconnect
    }
}
