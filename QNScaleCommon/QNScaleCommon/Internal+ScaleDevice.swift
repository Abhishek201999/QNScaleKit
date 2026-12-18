//
//  Internal+ScaleDevice.swift
//  QNScaleCommon
//
//  Created by Abhishek on 12/12/26.
//

import Foundation

extension Internal {
    public struct ScaleDevice: Hashable, Sendable {
        public let id: UUID
        public let name: String?
        
        public init(id: UUID, name: String?) {
            self.id = id
            self.name = name
        }
    }
}
