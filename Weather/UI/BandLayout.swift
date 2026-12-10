// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import CoreGraphics

/// How tall each city's band is. One open band, the rest share what is left.
/// With many cities the bands keep a comfortable minimum and the column scrolls.
enum BandLayout {
    static let minimumCollapsed: CGFloat = 76

    static func heights(count: Int, selected: Int, available: CGFloat) -> [CGFloat] {
        guard count > 1 else { return [available] }
        let others = CGFloat(count - 1)
        var collapsed = min(max(available * 0.55 / others, minimumCollapsed), available * 0.36)
        var expanded = available - collapsed * others
        if expanded < available * 0.42 {
            expanded = available * 0.42
            collapsed = max(minimumCollapsed, (available - expanded) / others)
        }
        return (0 ..< count).map { $0 == selected ? expanded : collapsed }
    }
}
