// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - LocationProviderSelector.kt

import Foundation

/// Selects enabled platform location sources worth listening to for a one-shot location fix.
///
/// Preserves the upstream Android 12 provider selection rules faithfully (including the
/// coarse-location GPS rule and passive exclusion) while allowing pure unit testing.
public enum LocationProviderSelector {
    public static let gpsProvider = "gps"
    public static let networkProvider = "network"
    public static let fusedProvider = "fused"

    /// Android 12 (`Build.VERSION_CODES.S`) API level constant.
    private static let sdkS = 31

    /// Returns `enabledProviders` eligible for listening given API level and granted permissions.
    public static func select(
        sdkInt: Int,
        fineGranted: Bool,
        coarseGranted: Bool,
        enabledProviders: [String]
    ) -> [String] {
        guard fineGranted || coarseGranted else { return [] }
        let coarseAllowsAllProviders = sdkInt >= sdkS
        var seen = Set<String>()
        var result: [String] = []
        for provider in enabledProviders {
            let eligible: Bool
            switch provider {
            case fusedProvider:
                eligible = sdkInt >= sdkS
            case gpsProvider:
                eligible = fineGranted || coarseAllowsAllProviders
            case networkProvider:
                eligible = true
            default:
                eligible = false
            }
            if eligible && !seen.contains(provider) {
                seen.insert(provider)
                result.append(provider)
            }
        }
        return result
    }
}
