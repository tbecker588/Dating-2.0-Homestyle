//
//  Item.swift
//  Dating 2.0 HomeStyle
//
//  Created by Thomas Becker on 17.05.26.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
