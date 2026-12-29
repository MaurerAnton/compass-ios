// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - AppViewModel.kt

import Foundation
import Combine

/// ViewModel managing app-wide theme (`AppNightMode`) with 1-second debounced persistence.
public final class AppViewModel: ObservableObject {
    public static let settingsDebounceSeconds: TimeInterval = 1.0

    private let settingsRepository: SettingsRepository
    private let scheduler: DebounceScheduler

    @Published public private(set) var nightMode: AppNightMode
    private var pendingNightModeWriteId: UUID?

    public init(
        settingsRepository: SettingsRepository,
        scheduler: DebounceScheduler = DispatchDebounceScheduler()
    ) {
        self.settingsRepository = settingsRepository
        self.scheduler = scheduler
        self.nightMode = settingsRepository.getNightMode()
    }

    /// Updates night mode immediately and persists after the 1-second debounce.
    public func setNightMode(_ newNightMode: AppNightMode) {
        nightMode = newNightMode
        if let pending = pendingNightModeWriteId {
            scheduler.cancel(pending)
        }
        pendingNightModeWriteId = scheduler.schedule(after: Self.settingsDebounceSeconds) { [weak self] in
            self?.pendingNightModeWriteId = nil
            self?.settingsRepository.setNightMode(newNightMode)
        }
    }
}
