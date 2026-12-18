//
//  QNScaleDevice.swift
//  QNScaleKit
//
//  Created by Abhishek on 12/12/26.
//

import Foundation
internal import QNScaleCommon

/// A discovered or connected BLE smart scale peripheral.
public struct QNScaleDevice: Identifiable, Hashable, Sendable {
    /// The CoreBluetooth peripheral identifier for this scale.
    public let id: UUID

    /// The advertised Bluetooth name of the scale, if available.
    public let name: String?

    private let storedInternalDevice: Internal.ScaleDevice

    init(internalDevice: Internal.ScaleDevice) {
        self.id = internalDevice.id
        self.name = internalDevice.name
        self.storedInternalDevice = internalDevice
    }

    var internalDevice: Internal.ScaleDevice {
        storedInternalDevice
    }
}
