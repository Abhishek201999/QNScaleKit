//
//  ContentView.swift
//  QNScaleKitExample
//
//  Created by Abhishek on 11/12/26.
//

import Combine
import SwiftUI
import QNScaleKit

@MainActor
final class ScaleViewModel: ObservableObject {
    @Published var devices: [QNScaleDevice] = []
    @Published var isScanning = false
    @Published var connectingDeviceID: UUID?
    @Published var connectedDevice: QNScaleDevice?
    @Published var batteryLevel: Int?
    @Published var latestMeasurement: QNScaleMeasurement?
    @Published var errorMessage: String?
    @Published var isDisconnectAlertPresented = false
    @Published var disconnectAlertMessage = ""
    @Published var selectedUnit: QNScaleUnit = .kg {
        didSet {
            scaleClient.unit = selectedUnit
        }
    }
    @Published var heightCm: Double = 167.6
    @Published var age: Int = 27
    @Published var biologicalSex: QNBiologicalSex = .male

    var userProfile: QNUserProfile {
        QNUserProfile(heightCm: heightCm, age: age, biologicalSex: biologicalSex)
    }

    private let scaleClient = QNScaleClient()

    init() {
        scaleClient.delegate = self
    }

    func toggleScan() {
        if isScanning {
            scaleClient.stopScan()
            isScanning = false
        } else {
            devices = []
            errorMessage = nil
            isScanning = true
            scaleClient.startScan()
        }
    }

    func connect(to device: QNScaleDevice) {
        errorMessage = nil
        batteryLevel = nil
        latestMeasurement = nil
        isScanning = false
        connectingDeviceID = device.id
        scaleClient.connect(to: device)
    }

    func disconnect() {
        scaleClient.disconnect()
    }
}

extension ScaleViewModel: QNScaleClientDelegate {
    nonisolated func scaleClient(_ client: QNScaleClient, didDiscover device: QNScaleDevice) {
        Task { @MainActor in
            devices.append(device)
        }
    }

    nonisolated func scaleClient(_ client: QNScaleClient, didConnect device: QNScaleDevice) {
        Task { @MainActor in
            connectingDeviceID = nil
            connectedDevice = device
            batteryLevel = nil
            latestMeasurement = nil
        }
    }

    nonisolated func scaleClient(_ client: QNScaleClient, didReceiveMeasurement measurement: QNScaleMeasurement, from device: QNScaleDevice) {
        Task { @MainActor in
            latestMeasurement = measurement
        }
    }

    nonisolated func scaleClient(_ client: QNScaleClient, didUpdateBatteryLevel batteryLevel: Int, from device: QNScaleDevice) {
        Task { @MainActor in
            self.batteryLevel = batteryLevel
        }
    }

    nonisolated func scaleClient(_ client: QNScaleClient, didDisconnect device: QNScaleDevice, error: QNScaleError?) {
        Task { @MainActor in
            connectingDeviceID = nil
            connectedDevice = nil
            batteryLevel = nil
            let deviceName = device.name ?? "Scale"
            if let error {
                disconnectAlertMessage = "\(deviceName) disconnected unexpectedly: \(error.localizedDescription)"
            } else {
                disconnectAlertMessage = "\(deviceName) disconnected."
            }
            isDisconnectAlertPresented = true
        }
    }

    nonisolated func scaleClient(_ client: QNScaleClient, didFailWithError error: QNScaleError) {
        Task { @MainActor in
            isScanning = false
            connectingDeviceID = nil
            errorMessage = error.localizedDescription
        }
    }
}

struct ContentView: View {
    @StateObject private var viewModel = ScaleViewModel()

    var body: some View {
        NavigationView {
            List {
                if let errorMessage = viewModel.errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                }

                if let connectedDevice = viewModel.connectedDevice {
                    Section("Connected Scale") {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(connectedDevice.name ?? "Unknown Scale")
                                    .font(.headline)
                                HStack(spacing: 8) {
                                    Text("GATT Ready (FFF0 / FFF1 / FFF2)")
                                        .foregroundStyle(.green)
                                    if let batteryLevel = viewModel.batteryLevel {
                                        Label("\(batteryLevel)%", systemImage: batterySymbolName(for: batteryLevel))
                                            .foregroundStyle(batteryLevel <= 20 ? .red : .secondary)
                                    }
                                }
                                .font(.caption)
                            }
                            Spacer()
                            Button("Disconnect", role: .destructive) {
                                viewModel.disconnect()
                            }
                        }

                        if viewModel.latestMeasurement == nil {
                            Text("Step on the scale to measure weight...")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let measurement = viewModel.latestMeasurement {
                    let displayedMeasurement = measurement.converted(to: viewModel.selectedUnit)
                    Section(viewModel.connectedDevice != nil ? "Live Measurement" : "Last Measurement") {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(displayedMeasurement.weight.formatted())
                                    .font(.system(size: 32, weight: .bold, design: .rounded))
                                Spacer()
                                Text(displayedMeasurement.isStable ? "Stable" : "Measuring...")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(
                                        Capsule()
                                            .fill(displayedMeasurement.isStable ? Color.green.opacity(0.15) : Color.orange.opacity(0.15))
                                    )
                                    .foregroundStyle(displayedMeasurement.isStable ? .green : .orange)
                            }

                            HStack(spacing: 16) {
                                Text("R1: \(displayedMeasurement.resistance1.map(String.init) ?? "—")")
                                Text("R2: \(displayedMeasurement.resistance2.map(String.init) ?? "—")")
                            }
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)

                        if let composition = displayedMeasurement.bodyComposition(for: viewModel.userProfile) {
                            BodyCompositionGrid(composition: composition)
                                .padding(.vertical, 4)
                        }
                    }
                }

                Section("Profile & Unit") {
                    Picker("Unit", selection: $viewModel.selectedUnit) {
                        Text("kg").tag(QNScaleUnit.kg)
                        Text("lb").tag(QNScaleUnit.lb)
                    }
                    .pickerStyle(.segmented)

                    Picker("Sex", selection: $viewModel.biologicalSex) {
                        Text("Male").tag(QNBiologicalSex.male)
                        Text("Female").tag(QNBiologicalSex.female)
                    }
                    .pickerStyle(.segmented)

                    Stepper(value: $viewModel.heightCm, in: 100...230, step: 0.5) {
                        HStack {
                            Text("Height")
                            Spacer()
                            Text(String(format: "%.1f cm", viewModel.heightCm))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }

                    Stepper(value: $viewModel.age, in: 10...100) {
                        HStack {
                            Text("Age")
                            Spacer()
                            Text("\(viewModel.age) yrs")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                }

                Section("Discovered Scales") {
                    if viewModel.devices.isEmpty {
                        Text(viewModel.isScanning ? "Scanning for nearby scales..." : "Tap Start Scan to look for scales.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(viewModel.devices) { device in
                            Button {
                                viewModel.connect(to: device)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(device.name ?? "Unknown Scale")
                                            .font(.headline)
                                        Text(device.id.uuidString)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if viewModel.connectingDeviceID == device.id {
                                        ProgressView()
                                    } else if viewModel.connectedDevice?.id == device.id {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(.green)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.connectingDeviceID != nil || viewModel.connectedDevice != nil)
                        }
                    }
                }
            }
            .navigationTitle("QNScaleKit")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(viewModel.isScanning ? "Stop Scan" : "Start Scan") {
                        viewModel.toggleScan()
                    }
                    .disabled(viewModel.connectingDeviceID != nil || viewModel.connectedDevice != nil)
                }
            }
            .alert("Scale Disconnected", isPresented: $viewModel.isDisconnectAlertPresented) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.disconnectAlertMessage)
            }
        }
    }

    private func batterySymbolName(for level: Int) -> String {
        switch level {
        case 88...100: return "battery.100"
        case 63..<88: return "battery.75"
        case 38..<63: return "battery.50"
        case 13..<38: return "battery.25"
        default: return "battery.0"
        }
    }
}

private struct BodyCompositionGrid: View {
    let composition: QNBodyComposition

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                metricCell(title: "BMI", value: String(format: "%.1f", composition.bmi))
                metricCell(title: "Body Fat", value: formatPercent(composition.bodyFatPercentage))
                metricCell(title: "Skeletal Muscle", value: formatPercent(composition.skeletalMusclePercentage))
                metricCell(title: "Muscle Mass", value: composition.muscleMass?.formatted() ?? "—")
                metricCell(title: "Fat-Free Mass", value: composition.fatFreeMass?.formatted() ?? "—")
                metricCell(title: "Body Water", value: formatPercent(composition.bodyWaterPercentage))
                metricCell(title: "Bone Mass", value: composition.boneMass?.formatted() ?? "—")
                metricCell(title: "Protein", value: formatPercent(composition.proteinPercentage))
                metricCell(title: "Subcutaneous Fat", value: formatPercent(composition.subcutaneousFatPercentage))
                metricCell(title: "Visceral Fat", value: composition.visceralFat.map(String.init) ?? "—")
                metricCell(title: "BMR", value: composition.bmrKcal.map { "\($0) kcal" } ?? "—")
                metricCell(title: "Metabolic Age", value: composition.metabolicAge.map(String.init) ?? "—")
            }

            if let bodyType = composition.bodyType {
                HStack {
                    Text("Body Type")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(bodyType.displayName)
                        .font(.subheadline.weight(.semibold))
                }
                .padding(.top, 2)
            } else {
                Text("Step barefoot on the scale for full body composition.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func metricCell(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.semibold).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func formatPercent(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.1f%%", value)
    }
}

#Preview {
    ContentView()
}
