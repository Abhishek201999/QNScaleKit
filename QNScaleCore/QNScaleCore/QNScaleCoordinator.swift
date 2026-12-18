//
//  QNScaleCoordinator.swift
//  QNScaleCore
//
//  Created by Abhishek on 14/12/26.
//

import Foundation
import QNScaleCommon
import QNScaleProtocol

final class QNScaleCoordinator: Internal.ScaleCoordinator {
    private enum HandshakeState {
        case idle
        case awaitingConfigAck(protocolVersion: UInt8)
        case awaitingTimeSyncAck
        case completed
    }

    weak var delegate: Delegate?

    private let bluetoothManager: Internal.BluetoothManager
    private let queue: DispatchQueue
    private var isScanning = false
    private var isScanPending = false
    private var seenDeviceIDs: Set<UUID> = []
    private var connectingDevice: Internal.ScaleDevice?
    private var connectedDevice: Internal.ScaleDevice?
    private var handshakeState: HandshakeState = .idle
    private var lastStableMeasurement: Internal.ScaleMeasurement?
    private var preferredUnit: Internal.ScaleUnit
    private var sessionUnit: Internal.ScaleUnit

    init(
        bluetoothManager: Internal.BluetoothManager,
        queue: DispatchQueue = .main,
        unit: Internal.ScaleUnit = .kg
    ) {
        self.bluetoothManager = bluetoothManager
        self.queue = queue
        self.preferredUnit = unit
        self.sessionUnit = unit
        self.bluetoothManager.delegate = self
    }

    func startScan() {
        queue.async { [weak self] in
            self?.performStartScan()
        }
    }

    func stopScan() {
        queue.async { [weak self] in
            self?.performStopScan()
        }
    }

    func connect(to device: Internal.ScaleDevice) {
        queue.async { [weak self] in
            self?.performConnect(to: device)
        }
    }

    func disconnect() {
        queue.async { [weak self] in
            self?.performDisconnect()
        }
    }

    func setUnit(_ unit: Internal.ScaleUnit) {
        queue.async { [weak self] in
            self?.preferredUnit = unit
        }
    }

    private func performStartScan() {
        guard !isScanning, !isScanPending else {
            delegate?.didFail(with: .scanAlreadyInProgress)
            return
        }

        if let error = terminalError(for: bluetoothManager.state) {
            delegate?.didFail(with: error)
            return
        }

        seenDeviceIDs.removeAll()

        if bluetoothManager.state == .poweredOn {
            isScanning = true
            bluetoothManager.startScanning()
        } else {
            isScanPending = true
        }
    }

    private func performStopScan() {
        guard isScanning || isScanPending else { return }
        let wasScanning = isScanning
        isScanning = false
        isScanPending = false

        if wasScanning {
            bluetoothManager.stopScanning()
        }
    }

    private func performConnect(to device: Internal.ScaleDevice) {
        performStopScan()

        guard connectingDevice == nil, connectedDevice == nil else {
            delegate?.didFail(with: .connectionAlreadyInProgress)
            return
        }

        if let error = terminalError(for: bluetoothManager.state) {
            delegate?.didFail(with: error)
            return
        }

        connectingDevice = device
        bluetoothManager.connect(to: device)
    }

    private func performDisconnect() {
        if let connected = connectedDevice {
            connectedDevice = nil
            handshakeState = .idle
            lastStableMeasurement = nil
            bluetoothManager.disconnect(from: connected)
            delegate?.didDisconnect(from: connected, error: nil)
            return
        }

        if let connecting = connectingDevice {
            connectingDevice = nil
            bluetoothManager.disconnect(from: connecting)
        }
    }

    private func terminalError(for state: Internal.BluetoothState) -> Internal.ScaleError? {
        switch state {
        case .poweredOff:
            return .bluetoothPoweredOff
        case .unauthorized:
            return .bluetoothUnauthorized
        case .unsupported:
            return .bluetoothUnsupported
        case .poweredOn, .resetting, .unknown:
            return nil
        }
    }
}

extension QNScaleCoordinator: Internal.BluetoothManager.Delegate {
    func didUpdateState(_ state: Internal.BluetoothState) {
        if state == .poweredOn, isScanPending {
            isScanPending = false
            isScanning = true
            bluetoothManager.startScanning()
            return
        }

        guard let error = terminalError(for: state) else { return }

        if isScanning || isScanPending {
            performStopScan()
            delegate?.didFail(with: error)
        }

        if connectingDevice != nil {
            connectingDevice = nil
            delegate?.didFail(with: error)
        }

        if let connected = connectedDevice {
            connectedDevice = nil
            handshakeState = .idle
            lastStableMeasurement = nil
            delegate?.didDisconnect(from: connected, error: error)
        }
    }

    func didDiscover(device: Internal.ScaleDevice) {
        guard isScanning, seenDeviceIDs.insert(device.id).inserted else { return }
        delegate?.didDiscover(device: device)
    }

    func didConnect(to device: Internal.ScaleDevice) {
        guard connectingDevice?.id == device.id else { return }
        connectingDevice = nil
        connectedDevice = device
        handshakeState = .idle
        lastStableMeasurement = nil
        sessionUnit = preferredUnit
        delegate?.didConnect(to: device)
    }

    func didFailToConnect(to device: Internal.ScaleDevice, error: Internal.ScaleError) {
        guard connectingDevice?.id == device.id else { return }
        connectingDevice = nil
        delegate?.didFail(with: error)
    }

    func didDisconnect(from device: Internal.ScaleDevice, error: Internal.ScaleError?) {
        if connectingDevice?.id == device.id {
            connectingDevice = nil
            delegate?.didFail(with: error ?? .unexpectedDisconnect)
            return
        }

        if connectedDevice?.id == device.id {
            connectedDevice = nil
            handshakeState = .idle
            lastStableMeasurement = nil
            delegate?.didDisconnect(from: device, error: error)
        }
    }

    func didReceive(data: Data, from device: Internal.ScaleDevice) {
        guard connectedDevice?.id == device.id else { return }
        guard let packet = ScaleProtocol.decode(data) else { return }

        switch packet {
        case .initInfo(let protocolVersion, _):
            guard case .idle = handshakeState else { return }
            handshakeState = .awaitingConfigAck(protocolVersion: protocolVersion)
            sessionUnit = preferredUnit
            sendPacket(
                ScaleProtocol.makeConfigCommand(
                    protocolVersion: protocolVersion,
                    unitByte: sessionUnit.rawValue
                ),
                to: device
            )

        case .configAck:
            guard case .awaitingConfigAck(let protocolVersion) = handshakeState else { return }
            handshakeState = .awaitingTimeSyncAck
            let timestamp = ScaleProtocol.scaleTimestamp()
            sendPacket(ScaleProtocol.makeLegacyTimeCommand(timestamp: timestamp), to: device)
            queue.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                guard let self,
                      self.connectedDevice?.id == device.id,
                      case .awaitingTimeSyncAck = self.handshakeState else {
                    return
                }
                self.sendPacket(
                    ScaleProtocol.makeTimeSyncCommand(protocolVersion: protocolVersion, timestamp: timestamp),
                    to: device
                )
            }

        case .timeSyncAck:
            handshakeState = .completed

        case .measurement(let measurement):
            if measurement.isStable {
                guard measurement != lastStableMeasurement else { return }
                lastStableMeasurement = measurement
            } else {
                lastStableMeasurement = nil
            }
            delegate?.didReceive(measurement: measurement, unit: sessionUnit, from: device)

        case .unknown:
            break
        }
    }

    func didUpdateBatteryLevel(_ level: Int, from device: Internal.ScaleDevice) {
        guard connectedDevice?.id == device.id else { return }
        delegate?.didUpdateBatteryLevel(level, from: device)
    }

    private func sendPacket(_ packet: Data, to device: Internal.ScaleDevice) {
        bluetoothManager.write(packet, to: device)
    }
}
