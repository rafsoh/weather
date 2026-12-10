// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

struct City: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    /// Region and country, for telling apart places with the same name.
    var region: String
    var latitude: Double
    var longitude: Double
    var timeZoneID: String
    var isCurrentLocation: Bool

    init(
        id: UUID = UUID(),
        name: String,
        region: String,
        latitude: Double,
        longitude: Double,
        timeZoneID: String,
        isCurrentLocation: Bool = false
    ) {
        self.id = id
        self.name = name
        self.region = region
        self.latitude = latitude
        self.longitude = longitude
        self.timeZoneID = timeZoneID
        self.isCurrentLocation = isCurrentLocation
    }

    var timeZone: TimeZone {
        TimeZone(identifier: timeZoneID) ?? .current
    }

    /// True when another saved city is within a few kilometres, so a search result is not added twice.
    func isNear(_ other: City) -> Bool {
        abs(latitude - other.latitude) < 0.05 && abs(longitude - other.longitude) < 0.05
    }
}
