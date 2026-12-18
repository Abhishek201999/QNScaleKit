//
//  QNScaleKit.swift
//  QNScaleKit
//
//  Created by Abhishek on 11/12/26.
//

import Foundation
internal import QNScaleCommon
internal import QNScaleCore

/// Receives BLE discovery, connection, measurement, and error events from a `QNScaleClient`.
///
/// All delegate callbacks are delivered on the main queue.
public protocol QNScaleClientDelegate: AnyObject {
    /// Called when a compatible scale is discovered during scanning.
    func scaleClient(_ client: QNScaleClient, didDiscover device: QNScaleDevice)

    /// Called once the BLE connection, GATT discovery, and notification setup complete.
    func scaleClient(_ client: QNScaleClient, didConnect device: QNScaleDevice)

    /// Called when the connected scale emits a weight measurement.
    ///
    /// Intermediate unstable readings are delivered as they arrive; identical repeated
    /// stable readings within the same weighing cycle are deduplicated.
    func scaleClient(_ client: QNScaleClient, didReceiveMeasurement measurement: QNScaleMeasurement, from device: QNScaleDevice)

    /// Called when the connected scale reports its battery percentage (`0...100`), if supported.
    func scaleClient(_ client: QNScaleClient, didUpdateBatteryLevel batteryLevel: Int, from device: QNScaleDevice)

    /// Called when the scale disconnects.
    /// - Parameters:
    ///   - client: The client reporting the event.
    ///   - device: The disconnected scale.
    ///   - error: `nil` when disconnected via `disconnect()`, or an error if the link dropped unexpectedly.
    func scaleClient(_ client: QNScaleClient, didDisconnect device: QNScaleDevice, error: QNScaleError?)

    /// Called when a scan or connection attempt fails.
    func scaleClient(_ client: QNScaleClient, didFailWithError error: QNScaleError)
}

public extension QNScaleClientDelegate {
    func scaleClient(_ client: QNScaleClient, didUpdateBatteryLevel batteryLevel: Int, from device: QNScaleDevice) {}
}

/// Entry point for discovering, connecting to, and receiving weight measurements from supported BLE smart scales.
public final class QNScaleClient {
    /// The delegate that receives scale lifecycle and measurement callbacks on the main queue.
    public weak var delegate: QNScaleClientDelegate?

    /// Preferred display and output unit configured on the scale during connection.
    ///
    /// Changing this property configures the scale on subsequent connections and determines the
    /// `unit` used for measurements emitted by `QNScaleClientDelegate`.
    public var unit: QNScaleUnit {
        didSet {
            coordinator.setUnit(unit.internalUnit)
        }
    }

    private let coordinator: Internal.ScaleCoordinator
    private let delegateProxy: CoordinatorDelegateProxy

    /// Creates a new scale client instance.
    /// - Parameter unit: Preferred display unit to send to the scale during connection. Defaults to `.kg`.
    public init(unit: QNScaleUnit = .kg) {
        self.unit = unit
        self.coordinator = ScaleCoordinatorProvider.make(unit: unit.internalUnit)
        self.delegateProxy = CoordinatorDelegateProxy()
        self.delegateProxy.client = self
        self.coordinator.delegate = delegateProxy
    }

    /// Starts scanning for nearby supported scales.
    public func startScan() {
        coordinator.startScan()
    }

    /// Stops an active or pending scan.
    public func stopScan() {
        coordinator.stopScan()
    }

    /// Connects to a discovered scale and prepares it to stream measurements.
    public func connect(to device: QNScaleDevice) {
        coordinator.connect(to: device.internalDevice)
    }

    /// Disconnects from the currently connected or pending scale.
    public func disconnect() {
        coordinator.disconnect()
    }
}

private final class CoordinatorDelegateProxy: Internal.ScaleCoordinator.Delegate {
    weak var client: QNScaleClient?

    func didDiscover(device: Internal.ScaleDevice) {
        let publicDevice = QNScaleDevice(internalDevice: device)
        DispatchQueue.main.async { [weak self] in
            guard let client = self?.client else { return }
            client.delegate?.scaleClient(client, didDiscover: publicDevice)
        }
    }

    func didConnect(to device: Internal.ScaleDevice) {
        let publicDevice = QNScaleDevice(internalDevice: device)
        DispatchQueue.main.async { [weak self] in
            guard let client = self?.client else { return }
            client.delegate?.scaleClient(client, didConnect: publicDevice)
        }
    }

    func didReceive(
        measurement: Internal.ScaleMeasurement,
        unit: Internal.ScaleUnit,
        from device: Internal.ScaleDevice
    ) {
        let publicMeasurement = QNScaleMeasurement(internalMeasurement: measurement, unit: unit)
        let publicDevice = QNScaleDevice(internalDevice: device)
        DispatchQueue.main.async { [weak self] in
            guard let client = self?.client else { return }
            client.delegate?.scaleClient(
                client,
                didReceiveMeasurement: publicMeasurement,
                from: publicDevice
            )
        }
    }

    func didUpdateBatteryLevel(_ level: Int, from device: Internal.ScaleDevice) {
        let publicDevice = QNScaleDevice(internalDevice: device)
        DispatchQueue.main.async { [weak self] in
            guard let client = self?.client else { return }
            client.delegate?.scaleClient(
                client,
                didUpdateBatteryLevel: level,
                from: publicDevice
            )
        }
    }

    func didDisconnect(from device: Internal.ScaleDevice, error: Internal.ScaleError?) {
        let publicDevice = QNScaleDevice(internalDevice: device)
        let publicError = error.map(QNScaleError.init)
        DispatchQueue.main.async { [weak self] in
            guard let client = self?.client else { return }
            client.delegate?.scaleClient(
                client,
                didDisconnect: publicDevice,
                error: publicError
            )
        }
    }

    func didFail(with error: Internal.ScaleError) {
        let publicError = QNScaleError(error)
        DispatchQueue.main.async { [weak self] in
            guard let client = self?.client else { return }
            client.delegate?.scaleClient(client, didFailWithError: publicError)
        }
    }
}
