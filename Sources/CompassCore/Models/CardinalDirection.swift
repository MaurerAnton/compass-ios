// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - CardinalDirection.kt

import Foundation

/// The 16-point compass cardinal and intercardinal directions, ordered clockwise from North.
public enum CardinalDirection: String, CaseIterable, Equatable, Hashable, Sendable {
    case north
    case northNortheast
    case northeast
    case eastNortheast
    case east
    case eastSoutheast
    case southeast
    case southSoutheast
    case south
    case southSouthwest
    case southwest
    case westSouthwest
    case west
    case westNorthwest
    case northwest
    case northNorthwest

    /// Full English display label matching the upstream string resources.
    public var label: String {
        switch self {
        case .north: return "North"
        case .northNortheast: return "North-northeast"
        case .northeast: return "Northeast"
        case .eastNortheast: return "East-northeast"
        case .east: return "East"
        case .eastSoutheast: return "East-southeast"
        case .southeast: return "Southeast"
        case .southSoutheast: return "South-southeast"
        case .south: return "South"
        case .southSouthwest: return "South-southwest"
        case .southwest: return "Southwest"
        case .westSouthwest: return "West-southwest"
        case .west: return "West"
        case .westNorthwest: return "West-northwest"
        case .northwest: return "Northwest"
        case .northNorthwest: return "North-northwest"
        }
    }

    /// Single-letter cardinal abbreviation (N, E, S, W) for the four principal directions.
    public var shortLabel: String {
        switch self {
        case .north: return "N"
        case .east: return "E"
        case .south: return "S"
        case .west: return "W"
        case .northNortheast: return "NNE"
        case .northeast: return "NE"
        case .eastNortheast: return "ENE"
        case .eastSoutheast: return "ESE"
        case .southeast: return "SE"
        case .southSoutheast: return "SSE"
        case .southSouthwest: return "SSW"
        case .southwest: return "SW"
        case .westSouthwest: return "WSW"
        case .westNorthwest: return "WNW"
        case .northwest: return "NW"
        case .northNorthwest: return "NNW"
        }
    }
}
