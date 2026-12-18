//
//  ScaleCoordinatorProvider.swift
//  QNScaleCore
//
//  Created by Abhishek on 14/12/26.
//

import Foundation
import QNScaleCommon
import QNScaleBluetooth

public enum ScaleCoordinatorProvider {
    public static func make(unit: Internal.ScaleUnit = .kg) -> Internal.ScaleCoordinator {
        let workQueue = DispatchQueue(label: "com.qnscalekit.ble", qos: .userInitiated)
        let bluetoothManager = BluetoothManagerProvider.make(queue: workQueue)
        return QNScaleCoordinator(bluetoothManager: bluetoothManager, queue: workQueue, unit: unit)
    }
}
