//
//  Internal+ScaleCoordinator.swift
//  QNScaleCommon
//
//  Created by Abhishek on 14/12/26.
//

extension Internal {
    public protocol ScaleCoordinatorDelegate: AnyObject {
        func didDiscover(device: Internal.ScaleDevice)
        func didConnect(to device: Internal.ScaleDevice)
        func didDisconnect(from device: Internal.ScaleDevice, error: Internal.ScaleError?)
        func didFail(with error: Internal.ScaleError)
        func didReceive(
            measurement: Internal.ScaleMeasurement,
            unit: Internal.ScaleUnit,
            from device: Internal.ScaleDevice
        )
        func didUpdateBatteryLevel(_ level: Int, from device: Internal.ScaleDevice)
    }

    public protocol ScaleCoordinator: AnyObject {
        typealias Delegate = ScaleCoordinatorDelegate

        var delegate: Delegate? { get set }
        func startScan()
        func stopScan()
        func connect(to device: Internal.ScaleDevice)
        func disconnect()
        func setUnit(_ unit: Internal.ScaleUnit)
    }
}
