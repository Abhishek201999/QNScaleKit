//
//  Internal+BluetoothManager.swift
//  QNScaleCommon
//
//  Created by Abhishek on 14/12/26.
//
import Foundation

extension Internal {
    public protocol BluetoothManagerDelegate: AnyObject {
        func didUpdateState(_ state: Internal.BluetoothState)
        func didDiscover(device: Internal.ScaleDevice)
        func didConnect(to device: Internal.ScaleDevice)
        func didFailToConnect(to device: Internal.ScaleDevice, error: Internal.ScaleError)
        func didDisconnect(from device: Internal.ScaleDevice, error: Internal.ScaleError?)
        func didReceive(data: Data, from device: Internal.ScaleDevice)
        func didUpdateBatteryLevel(_ level: Int, from device: Internal.ScaleDevice)
    }

    public protocol BluetoothManager: AnyObject {
        typealias Delegate = BluetoothManagerDelegate
        
        var delegate: Delegate? { get set }
        var state: Internal.BluetoothState { get }
        func startScanning()
        func stopScanning()
        func connect(to device: Internal.ScaleDevice)
        func disconnect(from device: Internal.ScaleDevice)
        func write(_ data: Data, to device: Internal.ScaleDevice)
    }
}
