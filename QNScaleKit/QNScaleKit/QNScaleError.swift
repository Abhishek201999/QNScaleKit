//
//  QNScaleError.swift
//  QNScaleKit
//
//  Created by Abhishek on 15/12/26.
//

import Foundation
internal import QNScaleCommon

/// Errors reported by `QNScaleClient` during scanning, connection, or measurement.
public enum QNScaleError: Error, Equatable, Sendable, LocalizedError {
    /// Bluetooth is turned off on the host device.
    case bluetoothPoweredOff
    /// The app is not authorized to use Bluetooth.
    case bluetoothUnauthorized
    /// Bluetooth Low Energy is unavailable or unsupported on the host device.
    case bluetoothUnsupported
    /// `startScan()` was called while a scan is already active.
    case scanAlreadyInProgress
    /// The target scale is no longer in the discovered peripheral cache.
    case deviceNotFound
    /// `connect(to:)` was called while a connection is already active or pending.
    case connectionAlreadyInProgress
    /// The BLE connection or notification setup failed.
    case connectionFailed
    /// The peripheral does not expose the expected scale GATT service or characteristics.
    case unsupportedDevice
    /// An active connection dropped unexpectedly.
    case disconnected

    init(_ internalError: Internal.ScaleError) {
        switch internalError {
        case .bluetoothPoweredOff:
            self = .bluetoothPoweredOff
        case .bluetoothUnauthorized:
            self = .bluetoothUnauthorized
        case .bluetoothUnsupported:
            self = .bluetoothUnsupported
        case .scanAlreadyInProgress:
            self = .scanAlreadyInProgress
        case .deviceNotFound:
            self = .deviceNotFound
        case .connectionAlreadyInProgress:
            self = .connectionAlreadyInProgress
        case .connectionFailed, .notificationEnabledFailed:
            self = .connectionFailed
        case .serviceNotFound, .characteristicNotFound:
            self = .unsupportedDevice
        case .unexpectedDisconnect:
            self = .disconnected
        }
    }

    /// A user-readable description of the error.
    public var errorDescription: String? {
        switch self {
        case .bluetoothPoweredOff:
            return "Bluetooth is powered off. Please turn on Bluetooth to scan for scales."
        case .bluetoothUnauthorized:
            return "Bluetooth permission is denied. Please allow Bluetooth access in Settings."
        case .bluetoothUnsupported:
            return "Bluetooth Low Energy is not supported on this device."
        case .scanAlreadyInProgress:
            return "A scan is already in progress."
        case .deviceNotFound:
            return "The selected scale is no longer available. Please scan again."
        case .connectionAlreadyInProgress:
            return "A connection is already in progress."
        case .connectionFailed:
            return "Failed to connect to the scale."
        case .unsupportedDevice:
            return "The selected device does not support the required scale service."
        case .disconnected:
            return "The scale disconnected unexpectedly."
        }
    }
}
