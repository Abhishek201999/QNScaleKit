//
//  CoreBluetoothManager.swift
//  QNScaleBluetooth
//
//  Created by Abhishek on 14/12/26.
//

import QNScaleCommon
import Foundation
import CoreBluetooth

final class CoreBluetoothManager: NSObject, Internal.BluetoothManager {
    weak var delegate: Delegate? {
        didSet {
            startCentralManagerIfNeeded()
        }
    }
    private(set) var state: Internal.BluetoothState = .unknown
    private let queue: DispatchQueue?
    private var centralManager: CBCentralManager?
    private var peripherals: [UUID: CBPeripheral] = [:]
    private let advertisedServiceUUID = CBUUID(string: "FFE0")
    private let scaleServiceUUID = CBUUID(string: "FFF0")
    private let scaleNotifyCharacteristicUUID = CBUUID(string: "FFF1")
    private let scaleWriteCharacteristicUUID = CBUUID(string: "FFF2")
    private let batteryServiceUUID = CBUUID(string: "180F")
    private let batteryLevelCharacteristicUUID = CBUUID(string: "2A19")
    
    private var connectedPeripheral: CBPeripheral?
    private var scaleWriteCharacteristic: CBCharacteristic?
    private var scaleNotifyCharacteristic: CBCharacteristic?
    private var batteryLevelCharacteristic: CBCharacteristic?
    private var isGATTReady = false
    
    init(queue: DispatchQueue? = nil) {
        self.queue = queue
        super.init()
    }

    private func startCentralManagerIfNeeded() {
        guard centralManager == nil else { return }
        if let queue {
            queue.async { [weak self] in
                guard let self, self.centralManager == nil else { return }
                self.centralManager = CBCentralManager(delegate: self, queue: queue)
            }
        } else {
            self.centralManager = CBCentralManager(delegate: self, queue: nil)
        }
    }
    
    func startScanning() {
        guard centralManager?.state == .poweredOn else { return }
        centralManager?.scanForPeripherals(withServices: [advertisedServiceUUID], options: nil)
        
    }
    
    func stopScanning() {
        guard centralManager?.state == .poweredOn else { return }
        centralManager?.stopScan()
    }
    
    func connect(to device: Internal.ScaleDevice) {
        guard let peripheral = peripherals[device.id] else {
            delegate?.didFailToConnect(to: device, error: .deviceNotFound)
            return
        }
        
        guard let state = centralManager?.state, state == .poweredOn else {
            switch self.state {
            case .poweredOn: break
            case .poweredOff: delegate?.didFailToConnect(to: device, error: .bluetoothPoweredOff)
            case .unauthorized: delegate?.didFailToConnect(to: device, error: .bluetoothUnauthorized)
            case .unknown, .unsupported, .resetting: delegate?.didFailToConnect(to: device, error: .bluetoothUnsupported)
            }
            return
        }
        
        peripheral.delegate = self
        centralManager?.connect(peripheral, options: nil)
    }
    
    func disconnect(from device: Internal.ScaleDevice) {
        let peripheral = peripherals[device.id] ?? connectedPeripheral
        guard let peripheral else { return }
        centralManager?.cancelPeripheralConnection(peripheral)
    }
    
    func write(_ data: Data, to device: Internal.ScaleDevice) {
        guard isGATTReady, let peripheral = connectedPeripheral, peripheral.identifier == device.id, let scaleWriteCharacteristic else { return }
        peripheral.writeValue(data, for: scaleWriteCharacteristic, type: .withoutResponse)
    }
}

extension CoreBluetoothManager: CBCentralManagerDelegate {
    
    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        connectedPeripheral = peripheral
        isGATTReady = false
        peripheral.discoverServices([scaleServiceUUID, batteryServiceUUID])
    }
    
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            state = .poweredOn
        case .poweredOff:
            state = .poweredOff
        case .unauthorized:
            state = .unauthorized
        case .unsupported:
            state = .unsupported
        case .resetting:
            state = .resetting
        case .unknown:
            state = .unknown
        @unknown default:
            state = .unknown
        }
        delegate?.didUpdateState(state)
    }
    
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
        peripherals[peripheral.identifier] = peripheral
        let name = peripheral.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String)
        let device = Internal.ScaleDevice(id: peripheral.identifier, name: name)
        delegate?.didDiscover(device: device)
    }
    
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: (any Error)?) {
        let wasTrackingPeripheral = isGATTReady || connectedPeripheral?.identifier == peripheral.identifier
        clearConnectionState()
        guard wasTrackingPeripheral else { return }
        delegate?.didDisconnect(from: peripheral.toInternalScaleDevice(), error: error != nil ? .unexpectedDisconnect : nil)
    }
    
    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: (any Error)?) {
        clearConnectionState()
        delegate?.didFailToConnect(to: peripheral.toInternalScaleDevice(), error: .connectionFailed)
    }
}

extension CoreBluetoothManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: (any Error)?) {
        guard error == nil, let service = peripheral.services?.first(where: { $0.uuid == scaleServiceUUID }) else {
            failPendingConnection(for: peripheral, error: .serviceNotFound)
            return
        }
        peripheral.discoverCharacteristics([scaleNotifyCharacteristicUUID, scaleWriteCharacteristicUUID], for: service)
        if let batteryService = peripheral.services?.first(where: { $0.uuid == batteryServiceUUID }) {
            peripheral.discoverCharacteristics([batteryLevelCharacteristicUUID], for: batteryService)
        }
    }
    
    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: (any Error)?) {
        switch service.uuid {
        case scaleServiceUUID:
            guard error == nil,
                  let characteristics = service.characteristics,
                  let notify = characteristics.first(where: { $0.uuid == scaleNotifyCharacteristicUUID }),
                  let write = characteristics.first(where: { $0.uuid == scaleWriteCharacteristicUUID }) else {
                failPendingConnection(for: peripheral, error: .characteristicNotFound)
                return
            }

            scaleNotifyCharacteristic = notify
            scaleWriteCharacteristic = write
            peripheral.setNotifyValue(true, for: notify)

        case batteryServiceUUID:
            guard error == nil,
                  let batteryChar = service.characteristics?.first(where: { $0.uuid == batteryLevelCharacteristicUUID }) else {
                return
            }
            batteryLevelCharacteristic = batteryChar
            if isGATTReady {
                startBatteryUpdates(for: batteryChar, on: peripheral)
            }

        default:
            break
        }
    }
    
    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: (any Error)?) {
        guard characteristic.uuid == scaleNotifyCharacteristicUUID else { return }
        guard error == nil, characteristic.isNotifying else {
            failPendingConnection(for: peripheral, error: .notificationEnabledFailed)
            return
        }
        isGATTReady = true
        delegate?.didConnect(to: peripheral.toInternalScaleDevice())
        if let batteryLevelCharacteristic {
            startBatteryUpdates(for: batteryLevelCharacteristic, on: peripheral)
        }
    }
    
    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: (any Error)?) {
        guard error == nil, let data = characteristic.value else { return }
        if characteristic.uuid == scaleNotifyCharacteristicUUID {
            delegate?.didReceive(data: data, from: peripheral.toInternalScaleDevice())
        } else if characteristic.uuid == batteryLevelCharacteristicUUID, let rawLevel = data.first {
            delegate?.didUpdateBatteryLevel(min(Int(rawLevel), 100), from: peripheral.toInternalScaleDevice())
        }
    }

    private func startBatteryUpdates(for characteristic: CBCharacteristic, on peripheral: CBPeripheral) {
        peripheral.readValue(for: characteristic)
        if characteristic.properties.contains(.notify), !characteristic.isNotifying {
            peripheral.setNotifyValue(true, for: characteristic)
        }
    }
    
    private func failPendingConnection(for peripheral: CBPeripheral, error: Internal.ScaleError) {
        isGATTReady = false
        clearConnectionState()
        centralManager?.cancelPeripheralConnection(peripheral)
        delegate?.didFailToConnect(to: peripheral.toInternalScaleDevice(), error: error)
    }

    private func clearConnectionState() {
        connectedPeripheral = nil
        scaleNotifyCharacteristic = nil
        scaleWriteCharacteristic = nil
        batteryLevelCharacteristic = nil
        isGATTReady = false
    }
}

extension CBPeripheral {
    func toInternalScaleDevice() -> Internal.ScaleDevice {
        return .init(id: identifier, name: name)
    }
}
