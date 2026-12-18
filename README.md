# QNScaleKit

An unofficial, pure-Swift iOS SDK for discovering, connecting to, and reading real-time weight, battery level, and bioelectrical impedance (BIA) body composition metrics from compatible Bluetooth Low Energy (BLE) smart scales.

> [!IMPORTANT]
> **Unofficial & Non-Affiliation Notice**  
> `QNScaleKit` is an independent, community-developed open-source project built using standard Apple `CoreBluetooth` APIs. It is **not affiliated with, endorsed by, sponsored by, or officially connected to** Actofit, Qingniu (Yolanda), or any other hardware manufacturer. Any product or model names mentioned for compatibility are trademarks of their respective owners.

---

## Features

- **Pure Swift & CoreBluetooth**: Zero third-party dependencies and no bundled vendor binaries.
- **Live & Stable Weight Streaming**: Emits live weight updates as you step on the scale and deduplicates identical stabilized readings.
- **Dual Unit Support**: Configure `.kg` or `.lb` on the scale and convert measurements/body composition on the fly.
- **Body Composition (BIA) Estimates**: Computes BMI, body fat %, fat mass, fat-free mass, muscle mass, skeletal muscle %, body water %, bone mass, protein %, BMR, subcutaneous fat %, visceral fat, metabolic age, and body type when bare-foot impedance is available.
- **Battery Level Reporting**: Reads and subscribes to the standard BLE Battery Service (`0x180F` / `0x2A19`) when exposed by the scale.
- **Clean Public Surface**: Internal protocol, GATT, and CoreBluetooth details are encapsulated behind `QNScaleKit`'s public types.

## Tested Hardware

Verified end-to-end on physical iOS hardware with:

- **Actofit SmartScale** (advertised BLE name: `WS1Actofit`)
  - BLE discovery (`0xFFE0`), GATT scale communication (`0xFFF0` / `0xFFF1` / `0xFFF2`), and standard BLE Battery Service (`0x180F` / `0x2A19`)
  - Live and stabilized weight readings in `.kg` and `.lb`
  - Bare-foot dual-frequency resistance (`resistance1` / `resistance2`) and derived body composition metrics

Other scales using the same BLE protocol and GATT layout may also work, though only the device above has been hardware-tested.

## Requirements

- **iOS 15.0+**
- **Xcode 16+** / Swift 5+
- Physical iOS device with Bluetooth enabled (BLE scanning does not run on the iOS Simulator)

---

## Installation (XCFramework)

1. Build `QNScaleKit.xcframework` using the steps in [Building the XCFramework](#building-the-xcframework) (or download it from Releases if available).
2. Drag `QNScaleKit.xcframework` into your Xcode project.
3. Select your app target → **General** → **Frameworks, Libraries, and Embedded Content**, and set `QNScaleKit.xcframework` to **Embed & Sign**.

---

## Setup (`Info.plist`)

Add the Bluetooth usage description to your app's `Info.plist` (or Target → **Info**):

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>This app uses Bluetooth to discover and connect to nearby smart scales.</string>
```

---

## Quick Start

```swift
import QNScaleKit

final class ScaleManager: QNScaleClientDelegate {
    private let client = QNScaleClient(unit: .kg)
    private let userProfile = QNUserProfile(
        heightCm: 170.0,
        age: 28,
        biologicalSex: .male
    )

    init() {
        client.delegate = self
    }

    func start() {
        client.startScan()
    }

    // MARK: - QNScaleClientDelegate

    func scaleClient(_ client: QNScaleClient, didDiscover device: QNScaleDevice) {
        print("Discovered:", device.name ?? device.id.uuidString)
        client.stopScan()
        client.connect(to: device)
    }

    func scaleClient(_ client: QNScaleClient, didConnect device: QNScaleDevice) {
        print("Connected to:", device.name ?? "Scale")
    }

    func scaleClient(
        _ client: QNScaleClient,
        didReceiveMeasurement measurement: QNScaleMeasurement,
        from device: QNScaleDevice
    ) {
        print("Weight:", measurement.weight.formatted(), "Stable:", measurement.isStable)

        if measurement.isStable,
           let composition = measurement.bodyComposition(for: userProfile) {
            print("BMI:", String(format: "%.1f", composition.bmi))
            if let bodyFat = composition.bodyFatPercentage {
                print("Body Fat:", String(format: "%.1f%%", bodyFat))
            }
            if let bodyType = composition.bodyType {
                print("Body Type:", bodyType.displayName)
            }
        }
    }

    func scaleClient(
        _ client: QNScaleClient,
        didUpdateBatteryLevel batteryLevel: Int,
        from device: QNScaleDevice
    ) {
        print("Battery:", "\(batteryLevel)%")
    }

    func scaleClient(
        _ client: QNScaleClient,
        didDisconnect device: QNScaleDevice,
        error: QNScaleError?
    ) {
        print("Disconnected:", error?.localizedDescription ?? "Normal disconnect")
    }

    func scaleClient(_ client: QNScaleClient, didFailWithError error: QNScaleError) {
        print("Error:", error.localizedDescription)
    }
}
```

---

## API Overview

> All `QNScaleClientDelegate` callbacks are delivered on the **main queue**.

### `QNScaleClient`

- `init(unit: QNScaleUnit = .kg)` — Creates a client configured with the preferred output/scale display unit (`.kg` or `.lb`).
- `var delegate: QNScaleClientDelegate?` — Receives discovery, connection, measurement, battery, and error events.
- `var unit: QNScaleUnit` — Updates the unit for subsequent connections.
- `startScan()` / `stopScan()` — Starts or stops BLE scanning.
- `connect(to device: QNScaleDevice)` / `disconnect()` — Connects to or disconnects from a discovered scale.

### `QNScaleMeasurement` & `QNWeight`

- `weight: QNWeight` — Measured weight paired with `.kg` or `.lb` (`weight.value`, `weight.unit`, `weight.formatted()`, `weight.converted(to:)`).
- `isStable: Bool` — `true` once the scale finishes stabilizing the reading.
- `resistance1: Int?`, `resistance2: Int?` — Raw bioelectrical impedance values when bare-foot contact is detected.
- `converted(to: QNScaleUnit)` — Converts the measurement to `.kg` or `.lb` while preserving canonical precision.
- `bodyComposition(for: QNUserProfile) -> QNBodyComposition?` — Computes BMI (and full BIA metrics when impedance is present).

### `QNUserProfile`

- `init(heightCm: Double, age: Int, biologicalSex: QNBiologicalSex)`
- `init(heightFeet: Int, heightInches: Double, age: Int, biologicalSex: QNBiologicalSex)`

### `QNBodyComposition`

Contains `bmi` plus optional impedance-derived properties (`bodyFatPercentage`, `fatMass`, `fatFreeMass`, `muscleMass`, `skeletalMusclePercentage`, `bodyWaterPercentage`, `boneMass`, `proteinPercentage`, `bmrKcal`, `subcutaneousFatPercentage`, `visceralFat`, `metabolicAge`, `bodyType`) and `converted(to:)`.

---

## Architecture

The workspace is split into focused modules:

- `QNScaleKit` — Public facade and Swift-only API surface (`internal import` hides internal modules).
- `QNScaleCore` — Session state machine (`QNScaleCoordinator`) and BIA calculations (`BodyCompositionCalculator`).
- `QNScaleProtocol` — BLE packet framing, decoding, checksums, and command encoding.
- `QNScaleBluetooth` — `CoreBluetooth` central/peripheral manager implementation.
- `QNScaleCommon` — Shared internal models and protocols.
- `QNScaleKitExample` — Sample SwiftUI iOS app demonstrating live scanning, weighing, unit switching, battery display, and body composition metrics.

---

## Building the XCFramework

```zsh
xcodebuild archive \
  -project QNScaleKit/QNScaleKit.xcodeproj \
  -scheme QNScaleKit \
  -destination "generic/platform=iOS" \
  -archivePath build/QNScaleKit-iOS.xcarchive \
  SKIP_INSTALL=NO \
  BUILD_LIBRARY_FOR_DISTRIBUTION=YES \
  CODE_SIGNING_ALLOWED=NO

xcodebuild archive \
  -project QNScaleKit/QNScaleKit.xcodeproj \
  -scheme QNScaleKit \
  -destination "generic/platform=iOS Simulator" \
  -archivePath build/QNScaleKit-Simulator.xcarchive \
  SKIP_INSTALL=NO \
  BUILD_LIBRARY_FOR_DISTRIBUTION=YES

xcodebuild -create-xcframework \
  -archive build/QNScaleKit-iOS.xcarchive -framework QNScaleKit.framework \
  -archive build/QNScaleKit-Simulator.xcarchive -framework QNScaleKit.framework \
  -output build/QNScaleKit.xcframework
```

---

## Disclaimers

- **Not a Medical Device**: Weight and body composition metrics computed by `QNScaleKit` are wellness estimates for informational purposes only and are **not** intended to diagnose, treat, cure, or prevent any medical condition.
- **No Warranty**: Provided "AS IS" without warranty of any kind; see [LICENSE](LICENSE) for full terms.

## License

Released under the [MIT License](LICENSE).
