//
//  QNScaleCoreTests.swift
//  QNScaleCoreTests
//
//  Created by Abhishek on 18/12/26.
//

import Foundation
import Testing
import QNScaleCommon
import QNScaleProtocol
@testable import QNScaleCore

struct QNScaleCoreTests {

    private let testDevice = Internal.ScaleDevice(
        id: UUID(uuidString: "11111111-2222-3333-4444-555555555555")!,
        name: "QN-Scale"
    )

    private let otherDevice = Internal.ScaleDevice(
        id: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!,
        name: "QN-Scale-Other"
    )

    @Test func startScanDeduplicatesDiscoveredDevicesAndRejectsDuplicateScan() {
        let harness = CoordinatorHarness()
        harness.bluetooth.state = .poweredOn

        harness.coordinator.startScan()
        harness.flush()

        #expect(harness.bluetooth.startScanningCallCount == 1)

        harness.performOnQueue {
            harness.coordinator.didDiscover(device: testDevice)
            harness.coordinator.didDiscover(device: testDevice)
            harness.coordinator.didDiscover(device: otherDevice)
        }

        #expect(harness.delegate.discoveredDevices == [testDevice, otherDevice])

        harness.coordinator.startScan()
        harness.flush()

        #expect(harness.delegate.errors == [.scanAlreadyInProgress])
    }

    @Test func pendingScanStartsWhenBluetoothPowersOn() {
        let harness = CoordinatorHarness()
        harness.bluetooth.state = .resetting

        harness.coordinator.startScan()
        harness.flush()

        #expect(harness.bluetooth.startScanningCallCount == 0)
        #expect(harness.delegate.errors.isEmpty)

        harness.performOnQueue {
            harness.bluetooth.state = .poweredOn
            harness.coordinator.didUpdateState(.poweredOn)
        }

        #expect(harness.bluetooth.startScanningCallCount == 1)
    }

    @Test func terminalBluetoothStatesEmitErrorsAndDisconnectActiveSession() {
        let harness = CoordinatorHarness()
        harness.bluetooth.state = .poweredOff

        harness.coordinator.startScan()
        harness.flush()
        #expect(harness.delegate.errors == [.bluetoothPoweredOff])

        harness.bluetooth.state = .poweredOn
        harness.coordinator.connect(to: testDevice)
        harness.performOnQueue {
            harness.coordinator.didConnect(to: testDevice)
            harness.bluetooth.state = .unauthorized
            harness.coordinator.didUpdateState(.unauthorized)
        }

        #expect(harness.delegate.disconnections.count == 1)
        #expect(harness.delegate.disconnections.first?.device == testDevice)
        #expect(harness.delegate.disconnections.first?.error == .bluetoothUnauthorized)
    }

    @Test func fullHandshakeWritesConfigLegacyTimeAndTimeSyncPackets() async throws {
        let harness = CoordinatorHarness(unit: .lb)
        harness.bluetooth.state = .poweredOn

        harness.coordinator.connect(to: testDevice)
        harness.performOnQueue {
            harness.coordinator.didConnect(to: testDevice)
        }

        #expect(harness.delegate.connectedDevices == [testDevice])

        // 1. Scale sends initInfo (0x12, protocolVersion 0x15)
        let initInfo = Data(withChecksum([0x12, 0x0B, 0x15, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07]))
        harness.performOnQueue {
            harness.coordinator.didReceive(data: initInfo, from: testDevice)
        }

        // Expect 0x13 config command with unit byte 0x02 (.lb)
        #expect(harness.bluetooth.writtenPackets.count == 1)
        let configBytes = [UInt8](harness.bluetooth.writtenPackets[0].data)
        #expect(configBytes == [0x13, 0x09, 0x15, 0x02, 0x10, 0x00, 0x00, 0x00, 0x43])

        // 2. Scale sends configAck (0x14)
        let configAck = Data(withChecksum([0x14, 0x04, 0x15]))
        harness.performOnQueue {
            harness.coordinator.didReceive(data: configAck, from: testDevice)
        }

        // Expect immediate 0x02 legacyTime command
        #expect(harness.bluetooth.writtenPackets.count == 2)
        #expect(harness.bluetooth.writtenPackets[1].data.first == 0x02)

        // Wait >50 ms for delayed 0x20 timeSync command
        try await Task.sleep(nanoseconds: 100_000_000)
        harness.flush()

        #expect(harness.bluetooth.writtenPackets.count == 3)
        #expect(harness.bluetooth.writtenPackets[2].data.first == 0x20)

        // 3. Scale sends timeSyncAck (0x21) and then a measurement (0x10)
        let timeSyncAck = Data(withChecksum([0x21, 0x05, 0x15, 0x00]))
        let stablePacket = Data(withChecksum([0x10, 0x0B, 0x15, 0x1B, 0x00, 0x01, 0x02, 0x6D, 0x02, 0x11]))
        harness.performOnQueue {
            harness.coordinator.didReceive(data: timeSyncAck, from: testDevice)
            harness.coordinator.didReceive(data: stablePacket, from: testDevice)
        }

        #expect(harness.delegate.measurements.count == 1)
        #expect(harness.delegate.measurements[0].measurement.weightKg == 69.12)
        #expect(harness.delegate.measurements[0].unit == .lb)
    }

    @Test func sessionUnitSnapshotsAtConnectionAndAppliesNextSession() {
        let harness = CoordinatorHarness(unit: .kg)
        harness.bluetooth.state = .poweredOn

        harness.coordinator.connect(to: testDevice)
        harness.performOnQueue {
            harness.coordinator.didConnect(to: testDevice)
        }

        // Changing preferred unit mid-connection must not alter active sessionUnit.
        harness.coordinator.setUnit(.lb)
        let stablePacket = Data(withChecksum([0x10, 0x0B, 0x15, 0x1B, 0x00, 0x01, 0x02, 0x6D, 0x02, 0x11]))
        harness.performOnQueue {
            harness.coordinator.didReceive(data: stablePacket, from: testDevice)
        }

        #expect(harness.delegate.measurements.last?.unit == .kg)

        // Reconnect picks up the newly preferred unit (.lb).
        harness.coordinator.disconnect()
        harness.coordinator.connect(to: testDevice)
        harness.performOnQueue {
            harness.coordinator.didConnect(to: testDevice)
            harness.coordinator.didReceive(data: stablePacket, from: testDevice)
        }

        #expect(harness.delegate.measurements.last?.unit == .lb)
    }

    @Test func stableMeasurementsAreDeduplicatedUntilUnstablePacketResetsState() {
        let harness = CoordinatorHarness()
        harness.bluetooth.state = .poweredOn

        harness.coordinator.connect(to: testDevice)
        harness.performOnQueue {
            harness.coordinator.didConnect(to: testDevice)
        }

        let stablePacket = Data(withChecksum([0x10, 0x0B, 0x15, 0x1B, 0x00, 0x01, 0x02, 0x6D, 0x02, 0x11]))
        let unstablePacket = Data(withChecksum([0x10, 0x0B, 0x15, 0x1A, 0xF0, 0x00, 0x00, 0x00, 0x00, 0x00]))

        harness.performOnQueue {
            harness.coordinator.didReceive(data: stablePacket, from: testDevice)
            harness.coordinator.didReceive(data: stablePacket, from: testDevice)
            harness.coordinator.didReceive(data: unstablePacket, from: testDevice)
            harness.coordinator.didReceive(data: stablePacket, from: testDevice)
        }

        // First stable -> delivered; duplicate stable -> suppressed; unstable -> delivered; next stable -> delivered
        #expect(harness.delegate.measurements.count == 3)
        #expect(harness.delegate.measurements.map(\.measurement.isStable) == [true, false, true])
    }

    @Test func batteryLevelForwardsOnlyForConnectedDevice() {
        let harness = CoordinatorHarness()
        harness.bluetooth.state = .poweredOn

        // Ignored while disconnected
        harness.performOnQueue {
            harness.coordinator.didUpdateBatteryLevel(80, from: testDevice)
        }
        #expect(harness.delegate.batteryUpdates.isEmpty)

        harness.coordinator.connect(to: testDevice)
        harness.performOnQueue {
            harness.coordinator.didConnect(to: testDevice)
            harness.coordinator.didUpdateBatteryLevel(50, from: otherDevice)
            harness.coordinator.didUpdateBatteryLevel(66, from: testDevice)
        }

        #expect(harness.delegate.batteryUpdates.count == 1)
        #expect(harness.delegate.batteryUpdates[0].level == 66)
        #expect(harness.delegate.batteryUpdates[0].device == testDevice)
    }

    @Test func disconnectWhileConnectingReportsUnexpectedDisconnectError() {
        let harness = CoordinatorHarness()
        harness.bluetooth.state = .poweredOn

        harness.coordinator.connect(to: testDevice)
        harness.performOnQueue {
            harness.coordinator.didDisconnect(from: testDevice, error: nil)
        }

        #expect(harness.delegate.errors == [.unexpectedDisconnect])
    }

    private func withChecksum(_ body: [UInt8]) -> [UInt8] {
        let sum = body.reduce(UInt8(0), &+)
        return body + [sum]
    }
}

private final class CoordinatorHarness {
    let queue = DispatchQueue(label: "com.qnscalekit.tests.coordinator")
    let bluetooth = MockBluetoothManager()
    let delegate = MockCoordinatorDelegate()
    let coordinator: QNScaleCoordinator

    init(unit: Internal.ScaleUnit = .kg) {
        self.coordinator = QNScaleCoordinator(
            bluetoothManager: bluetooth,
            queue: queue,
            unit: unit
        )
        self.coordinator.delegate = delegate
    }

    func performOnQueue(_ work: () -> Void) {
        queue.sync(execute: work)
    }

    func flush() {
        queue.sync {}
    }
}

private final class MockBluetoothManager: Internal.BluetoothManager, @unchecked Sendable {
    weak var delegate: Delegate?
    var state: Internal.BluetoothState = .unknown

    private(set) var startScanningCallCount = 0
    private(set) var stopScanningCallCount = 0
    private(set) var connectedDevices: [Internal.ScaleDevice] = []
    private(set) var disconnectedDevices: [Internal.ScaleDevice] = []
    private(set) var writtenPackets: [(data: Data, device: Internal.ScaleDevice)] = []

    func startScanning() {
        startScanningCallCount += 1
    }

    func stopScanning() {
        stopScanningCallCount += 1
    }

    func connect(to device: Internal.ScaleDevice) {
        connectedDevices.append(device)
    }

    func disconnect(from device: Internal.ScaleDevice) {
        disconnectedDevices.append(device)
    }

    func write(_ data: Data, to device: Internal.ScaleDevice) {
        writtenPackets.append((data, device))
    }
}

private final class MockCoordinatorDelegate: Internal.ScaleCoordinatorDelegate, @unchecked Sendable {
    private(set) var discoveredDevices: [Internal.ScaleDevice] = []
    private(set) var connectedDevices: [Internal.ScaleDevice] = []
    private(set) var disconnections: [(device: Internal.ScaleDevice, error: Internal.ScaleError?)] = []
    private(set) var measurements: [(measurement: Internal.ScaleMeasurement, unit: Internal.ScaleUnit, device: Internal.ScaleDevice)] = []
    private(set) var batteryUpdates: [(level: Int, device: Internal.ScaleDevice)] = []
    private(set) var errors: [Internal.ScaleError] = []

    func didDiscover(device: Internal.ScaleDevice) {
        discoveredDevices.append(device)
    }

    func didConnect(to device: Internal.ScaleDevice) {
        connectedDevices.append(device)
    }

    func didDisconnect(from device: Internal.ScaleDevice, error: Internal.ScaleError?) {
        disconnections.append((device, error))
    }

    func didReceive(measurement: Internal.ScaleMeasurement, unit: Internal.ScaleUnit, from device: Internal.ScaleDevice) {
        measurements.append((measurement, unit, device))
    }

    func didUpdateBatteryLevel(_ level: Int, from device: Internal.ScaleDevice) {
        batteryUpdates.append((level, device))
    }

    func didFail(with error: Internal.ScaleError) {
        errors.append(error)
    }
}
