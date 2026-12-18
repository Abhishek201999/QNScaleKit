//
//  Internal+BluetoothState.swift
//  QNScaleCommon
//
//  Created by Abhishek on 14/12/26.
//

extension Internal {
    @frozen public enum BluetoothState: Equatable, Sendable {
        case poweredOff
        case poweredOn
        case resetting
        case unsupported
        case unauthorized
        case unknown
    }
}
