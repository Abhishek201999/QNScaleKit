//
//  BluetoothManagerProvider.swift
//  QNScaleBluetooth
//
//  Created by Abhishek on 14/12/26.
//

import Foundation
import QNScaleCommon

public enum BluetoothManagerProvider {
    public static func make(queue: DispatchQueue? = nil) -> Internal.BluetoothManager {
        CoreBluetoothManager(queue: queue)
    }
}
