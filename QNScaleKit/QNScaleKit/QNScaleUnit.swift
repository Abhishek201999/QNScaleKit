//
//  QNScaleUnit.swift
//  QNScaleKit
//
//  Created by Abhishek on 18/12/26.
//

import Foundation
internal import QNScaleCommon

/// Weight display and output unit supported by `QNScaleKit`.
public enum QNScaleUnit: String, CaseIterable, Equatable, Sendable {
    /// Kilograms (`kg`).
    case kg

    /// Pounds (`lb`).
    case lb

    /// Short display symbol (`"kg"` or `"lb"`).
    public var symbol: String {
        rawValue
    }

    init(internalUnit: Internal.ScaleUnit) {
        switch internalUnit {
        case .kg:
            self = .kg
        case .lb:
            self = .lb
        }
    }

    var internalUnit: Internal.ScaleUnit {
        switch self {
        case .kg:
            return .kg
        case .lb:
            return .lb
        }
    }
}
