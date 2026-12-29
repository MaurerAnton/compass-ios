// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - CompassViewModel.kt

import Foundation
import Combine

/// ViewModel coordinating compass readings, sensor accuracy, location status, and user settings.
///
/// Mirrors upstream `CompassViewModel`:
/// - Computes `CompassReading` with regime hysteresis via `CompassReadingCalculator`
/// - Applies World Magnetic Model declination when true north and a location are present
/// - Debounces sensor accuracy by 1 second before surfacing to UI / auto-show dialog
/// - Auto-shows sensor status dialog once per drop below high accuracy (re-armed at high)
/// - Debounces all preference writes to `SettingsRepository` by 1 second
public final class CompassViewModel: ObservableObject {
    public static let settingsDebounceSeconds: TimeInterval = 1.0
    public static let sensorAccuracyDebounceSeconds: TimeInterval = 1.0

    private let settingsRepository: SettingsRepository
    private let scheduler: DebounceScheduler

    // MARK: - Published UI state

    @Published public private(set) var compassReading: CompassReading = .initial
    @Published public private(set) var sensorAccuracy: SensorAccuracy = .unknown
    @Published public private(set) var shouldAutoShowSensorStatusDialog: Bool = false
    @Published public private(set) var trueNorth: Bool
    @Published public private(set) var hapticFeedback: Bool
    @Published public private(set) var screenOrientationLocked: Bool
    @Published public private(set) var sightingMode: Bool
    @Published public private(set) var autoShowSensorStatusDialogEnabled: Bool
    @Published public private(set) var showMagneticFieldStrength: Bool
    @Published public private(set) var magneticFieldStrength: Float?
    @Published public private(set) var expectedMagneticFieldStrength: Float?
    @Published public private(set) var location: GeoLocation?
    @Published public private(set) var locationStatus: LocationStatus = .notPresent
    @Published public var activeError: AppError?

    // MARK: - Internal state

    private var latestRotationMatrix: [Float]?
    private var latestMagneticFieldVector: (x: Float, y: Float, z: Float)?
    private var rawSensorAccuracy: SensorAccuracy = .unknown

    private var sensorStatusDialogShownForCurrentAccuracyDrop = false
    private var locationPermissionRequestDue = true

    private var pendingAccuracyDebounceId: UUID?

    private var pendingTrueNorthWriteId: UUID?
    private var pendingHapticWriteId: UUID?
    private var pendingOrientationLockedWriteId: UUID?
    private var pendingSightingModeWriteId: UUID?
    private var pendingAutoShowDialogWriteId: UUID?
    private var pendingShowMagneticWriteId: UUID?

    /// Weak reference to active sensor provider, if bound.
    public private(set) weak var sensorProvider: CompassSensorProviding?
    private var sensorCancellables = Set<AnyCancellable>()

    public init(
        settingsRepository: SettingsRepository,
        scheduler: DebounceScheduler = DispatchDebounceScheduler()
    ) {
        self.settingsRepository = settingsRepository
        self.scheduler = scheduler

        // Synchronous initial load from repository (never written back until user changes).
        self.trueNorth = settingsRepository.getTrueNorth()
        self.hapticFeedback = settingsRepository.getHapticFeedback()
        self.screenOrientationLocked = settingsRepository.getScreenOrientationLocked()
        self.sightingMode = settingsRepository.getSightingMode()
        self.autoShowSensorStatusDialogEnabled = settingsRepository.getAutoShowSensorStatusDialogEnabled()
        self.showMagneticFieldStrength = settingsRepository.getShowMagneticFieldStrength()
    }

    // MARK: - Sensor binding

    /// Binds a sensor provider and subscribes to events, authorization changes, and location fixes.
    public func bind(sensorProvider: CompassSensorProviding) {
        self.sensorProvider = sensorProvider
        sensorCancellables.removeAll()

        // Subscribe to location fixes first so synchronous location emissions during permission
        // handling are never dropped.
        sensorProvider.locationPublisher
            .sink { [weak self] fix in
                self?.setLocation(fix)
                self?.setLocationStatus(.present)
            }
            .store(in: &sensorCancellables)

        sensorProvider.eventsPublisher
            .sink { [weak self] event in
                self?.handleSensorEvent(event)
            }
            .store(in: &sensorCancellables)

        sensorProvider.locationAuthStatePublisher
            .sink { [weak self] state in
                self?.handleLocationAuthState(state)
            }
            .store(in: &sensorCancellables)
    }

    public func startSensors() {
        sensorProvider?.start()
        if trueNorth {
            handleTrueNorthLocationFlow()
        }
    }

    public func stopSensors() {
        sensorProvider?.stop()
    }

    public func handleSensorEvent(_ event: SensorEvent) {
        switch event {
        case .rotationVector(let vector):
            let matrix = MathUtils.rotationMatrixFromVector(vector)
            setDeviceRotation(matrix)
        case .magneticField(let x, let y, let z):
            setMagneticField(x: x, y: y, z: z)
        case .accuracy(let accuracy):
            setSensorAccuracy(accuracy)
        case .error(let appError):
            activeError = appError
            if appError == .noLocationProviderAvailable || appError == .locationDisabled || appError == .locationManagerNotPresent {
                setLocationStatus(.notPresent)
            }
        }
    }

    public func clearActiveError() {
        activeError = nil
    }

    public func handleLocationAuthState(_ state: LocationAuthState) {
        guard trueNorth else { return }
        switch state {
        case .authorized:
            requestLocationRefresh()
        case .denied:
            setLocationStatus(.permissionDenied)
        case .notDetermined:
            if locationStatus == .loading {
                // System permission request is already pending; wait for the user's choice.
                return
            }
            if consumeLocationPermissionRequest() {
                setLocationStatus(.loading)
                sensorProvider?.requestLocationPermission()
            } else {
                setLocationStatus(.permissionDenied)
            }
        }
    }

    // MARK: - Compass reading calculation

    /// Feeds a remapped 9-element device-to-world rotation matrix into the reading pipeline.
    public func setDeviceRotation(_ rotationMatrix: [Float]) {
        latestRotationMatrix = rotationMatrix
        recalculateReading()
    }

    private func recalculateReading() {
        guard let matrix = latestRotationMatrix else { return }
        let declination: Float
        if trueNorth, let location {
            declination = MathUtils.getMagneticDeclination(location: location)
        } else {
            declination = 0.0
        }
        if let next = try? CompassReadingCalculator.next(
            previous: compassReading,
            r: matrix,
            declinationDegrees: declination,
            sightingModeEnabled: sightingMode
        ) {
            compassReading = next
        }
    }

    // MARK: - Sensor accuracy

    public func setSensorAccuracy(_ accuracy: SensorAccuracy) {
        rawSensorAccuracy = accuracy
        if let pending = pendingAccuracyDebounceId {
            scheduler.cancel(pending)
        }
        pendingAccuracyDebounceId = scheduler.schedule(after: Self.sensorAccuracyDebounceSeconds) { [weak self] in
            self?.pendingAccuracyDebounceId = nil
            self?.applyDebouncedSensorAccuracy(accuracy)
        }
    }

    private func applyDebouncedSensorAccuracy(_ accuracy: SensorAccuracy) {
        sensorAccuracy = accuracy
        if accuracy == .high {
            sensorStatusDialogShownForCurrentAccuracyDrop = false
        } else if accuracy.isWarning &&
                    !sensorStatusDialogShownForCurrentAccuracyDrop &&
                    autoShowSensorStatusDialogEnabled {
            sensorStatusDialogShownForCurrentAccuracyDrop = true
            shouldAutoShowSensorStatusDialog = true
        }
    }

    public func onSensorStatusDialogAutoShown() {
        shouldAutoShowSensorStatusDialog = false
    }

    // MARK: - Settings

    public func setTrueNorth(_ newValue: Bool) {
        let wasTrue = trueNorth
        if newValue && !wasTrue {
            locationPermissionRequestDue = true
        }
        trueNorth = newValue
        recalculateReading()
        if newValue && !wasTrue {
            handleTrueNorthLocationFlow()
        }
        scheduleSettingsWrite(cancel: &pendingTrueNorthWriteId) { [weak self] in
            self?.settingsRepository.setTrueNorth(newValue)
        }
    }

    /// Returns whether location permission may be requested now and consumes the flag.
    /// Requested at most once per app start and once each time true north switches on.
    public func consumeLocationPermissionRequest() -> Bool {
        let due = locationPermissionRequestDue
        locationPermissionRequestDue = false
        return due
    }

    private func handleTrueNorthLocationFlow() {
        guard let provider = sensorProvider else { return }
        if consumeLocationPermissionRequest() {
            setLocationStatus(.loading)
        }
        provider.requestLocationPermission()
    }

    public func requestLocationRefresh() {
        guard trueNorth else { return }
        sensorProvider?.requestLocation()
    }

    public func setHapticFeedback(_ newValue: Bool) {
        hapticFeedback = newValue
        scheduleSettingsWrite(cancel: &pendingHapticWriteId) { [weak self] in
            self?.settingsRepository.setHapticFeedback(newValue)
        }
    }

    public func setScreenOrientationLocked(_ newValue: Bool) {
        screenOrientationLocked = newValue
        scheduleSettingsWrite(cancel: &pendingOrientationLockedWriteId) { [weak self] in
            self?.settingsRepository.setScreenOrientationLocked(newValue)
        }
    }

    public func setSightingMode(_ newValue: Bool) {
        sightingMode = newValue
        recalculateReading()
        scheduleSettingsWrite(cancel: &pendingSightingModeWriteId) { [weak self] in
            self?.settingsRepository.setSightingMode(newValue)
        }
    }

    public func setAutoShowSensorStatusDialogEnabled(_ newValue: Bool) {
        autoShowSensorStatusDialogEnabled = newValue
        scheduleSettingsWrite(cancel: &pendingAutoShowDialogWriteId) { [weak self] in
            self?.settingsRepository.setAutoShowSensorStatusDialogEnabled(newValue)
        }
    }

    public func setShowMagneticFieldStrength(_ newValue: Bool) {
        showMagneticFieldStrength = newValue
        scheduleSettingsWrite(cancel: &pendingShowMagneticWriteId) { [weak self] in
            self?.settingsRepository.setShowMagneticFieldStrength(newValue)
        }
    }

    // MARK: - Magnetic field strength

    public func setMagneticField(x: Float, y: Float, z: Float) {
        latestMagneticFieldVector = (x, y, z)
        magneticFieldStrength = MagneticFieldStrengthFilter.next(
            previous: magneticFieldStrength,
            x: x,
            y: y,
            z: z
        )
    }

    /// Convenience overload accepting an array matching upstream `setMagneticField(FloatArray)`.
    public func setMagneticField(_ values: [Float]) {
        guard values.count >= 3 else { return }
        setMagneticField(x: values[0], y: values[1], z: values[2])
    }

    // MARK: - Location

    public func setLocation(_ newLocation: GeoLocation?) {
        location = newLocation
        if let newLocation {
            expectedMagneticFieldStrength = MathUtils.getExpectedMagneticFieldStrength(location: newLocation)
        } else {
            expectedMagneticFieldStrength = nil
        }
        recalculateReading()
    }

    public func setLocationStatus(_ newStatus: LocationStatus) {
        locationStatus = newStatus
    }

    // MARK: - Private helpers

    private func scheduleSettingsWrite(cancel previousId: inout UUID?, action: @escaping () -> Void) {
        if let existing = previousId {
            scheduler.cancel(existing)
        }
        previousId = scheduler.schedule(after: Self.settingsDebounceSeconds, action: action)
    }

    /// Exposed for tests to inspect pending internal state if needed.
    public var hasPendingSensorAccuracyDebounce: Bool {
        pendingAccuracyDebounceId != nil
    }

    public var hasPendingSettingsWrites: Bool {
        pendingTrueNorthWriteId != nil
            || pendingHapticWriteId != nil
            || pendingOrientationLockedWriteId != nil
            || pendingSightingModeWriteId != nil
            || pendingAutoShowDialogWriteId != nil
            || pendingShowMagneticWriteId != nil
    }
}
