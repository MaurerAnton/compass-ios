// SPDX-License-Identifier: GPL-3.0-only
// Application entry point and navigation graph matching MainContent.kt & MainActivity.kt.

import SwiftUI
import Combine
import UIKit
import CompassCore

/// Navigation routes matching upstream `NavHost` destinations.
public enum CompassRoute: Hashable {
    case settings
    case license
    case thirdPartyLicenses
    case thirdPartyLicenseDetail(String)
}

/// Application delegate managing dynamic orientation locking matching upstream `screenOrientationLocked`.
final class CompassAppDelegate: NSObject, UIApplicationDelegate {
    static var orientationLock: UIInterfaceOrientationMask = .all

    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        Self.orientationLock
    }
}

@main
struct CompassApp: App {
    @UIApplicationDelegateAdaptor(CompassAppDelegate.self) private var appDelegate
    @StateObject private var appViewModel: AppViewModel
    @StateObject private var compassViewModel: CompassViewModel
    @State private var path: [CompassRoute] = []

    private let licenseRepository: LicenseRepository
    private let simulatedProvider: SimulatedCompassSensorProvider?
    private let realProvider: CoreMotionCompassSensorProvider?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var systemColorScheme

    init() {
        let isUITestMode = Self.hasArgument("--ui-test-mode")
        let shouldResetSettings = Self.hasArgument("--reset-settings")

        let repository = UserDefaultsSettingsRepository(defaults: .standard)
        if isUITestMode || shouldResetSettings {
            repository.resetAll()
        }

        if isUITestMode {
            if let initialTheme = Self.stringArgument("--ui-initial-theme") {
                switch initialTheme.lowercased() {
                case "dark": repository.setNightMode(.yes)
                case "light": repository.setNightMode(.no)
                default: repository.setNightMode(.followSystem)
                }
            }
            if Self.hasArgument("--ui-initial-true-north") {
                repository.setTrueNorth(true)
            }
            if Self.hasArgument("--ui-initial-show-field") {
                repository.setShowMagneticFieldStrength(true)
            }
            if Self.hasArgument("--ui-initial-sighting-disabled") {
                repository.setSightingMode(false)
            }
        }

        let appVM = AppViewModel(settingsRepository: repository)
        let compassVM = CompassViewModel(settingsRepository: repository)

        let licenseRepo = LicenseRepository.bundled(in: .main)
        self.licenseRepository = licenseRepo

        var simProvider: SimulatedCompassSensorProvider?
        var coreMotionProvider: CoreMotionCompassSensorProvider?

        if isUITestMode {
            let sim = SimulatedCompassSensorProvider.fromLaunchArguments(ProcessInfo.processInfo.arguments)
            simProvider = sim
            compassVM.bind(sensorProvider: sim)
        } else {
            let real = CoreMotionCompassSensorProvider()
            coreMotionProvider = real
            compassVM.bind(sensorProvider: real)
        }

        self.simulatedProvider = simProvider
        self.realProvider = coreMotionProvider
        self._appViewModel = StateObject(wrappedValue: appVM)
        self._compassViewModel = StateObject(wrappedValue: compassVM)

        if let initialRoute = Self.stringArgument("--ui-initial-route") {
            switch initialRoute.lowercased() {
            case "settings": self._path = State(initialValue: [.settings])
            case "license": self._path = State(initialValue: [.settings, .license])
            case "licenses": self._path = State(initialValue: [.settings, .thirdPartyLicenses])
            case "materialsymbols": self._path = State(initialValue: [.settings, .thirdPartyLicenses, .thirdPartyLicenseDetail("Material Symbols")])
            default: self._path = State(initialValue: [])
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            compassRoot
                .environment(\.compassPalette, palette)
                .preferredColorScheme(preferredColorScheme)
                .onAppear {
                    updateOrientationLock()
                    compassViewModel.startSensors()
                }
                .onChange(of: compassViewModel.screenOrientationLocked) { _ in
                    updateOrientationLock()
                }
                .onChange(of: scenePhase) { phase in
                    switch phase {
                    case .active:
                        compassViewModel.startSensors()
                    case .inactive, .background:
                        compassViewModel.stopSensors()
                    @unknown default:
                        break
                    }
                }
        }
    }

    @ViewBuilder
    private var compassRoot: some View {
        NavigationStack(path: $path) {
            CompassScreenView(
                viewModel: compassViewModel,
                onSettingsClick: { path.append(.settings) },
                onLocationReload: {
                    compassViewModel.requestLocationRefresh()
                }
            )
            .navigationBarHidden(true)
            .navigationDestination(for: CompassRoute.self) { route in
                switch route {
                case .settings:
                    SettingsScreenView(
                        appViewModel: appViewModel,
                        compassViewModel: compassViewModel,
                        onBackClick: { popLast() },
                        onLicenseClick: { path.append(.license) },
                        onThirdPartyLicensesClick: { path.append(.thirdPartyLicenses) }
                    )
                    .navigationBarHidden(true)

                case .license:
                    LicenseScreenView(
                        title: "GNU GPLv3",
                        licenseContent: licenseRepository.getAppLicenseContent(),
                        onBackClick: { popLast() }
                    )
                    .navigationBarHidden(true)

                case .thirdPartyLicenses:
                    ThirdPartyLicensesScreenView(
                        libraryNames: licenseRepository.getBundledThirdPartyLibraryNames(),
                        onBackClick: { popLast() },
                        onLibraryClick: { name in
                            path.append(.thirdPartyLicenseDetail(name))
                        }
                    )
                    .navigationBarHidden(true)

                case .thirdPartyLicenseDetail(let libraryName):
                    LicenseScreenView(
                        title: libraryName,
                        licenseContent: licenseRepository.getBundledThirdPartyLicenseContent(libraryName: libraryName),
                        onBackClick: { popLast() }
                    )
                    .navigationBarHidden(true)
                }
            }
        }
    }

    private var palette: CompassColorScheme {
        switch appViewModel.nightMode {
        case .followSystem:
            return systemColorScheme == .dark ? .dark : .light
        case .no:
            return .light
        case .yes:
            return .dark
        }
    }

    private var preferredColorScheme: ColorScheme? {
        switch appViewModel.nightMode {
        case .followSystem: return nil
        case .no: return .light
        case .yes: return .dark
        }
    }

    private func updateOrientationLock() {
        if compassViewModel.screenOrientationLocked {
            let isPortrait = UIScreen.main.bounds.height >= UIScreen.main.bounds.width
            CompassAppDelegate.orientationLock = isPortrait ? .portrait : .landscape
        } else {
            CompassAppDelegate.orientationLock = .all
        }
        if #available(iOS 16.0, *) {
            if let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: CompassAppDelegate.orientationLock))
            }
        }
    }

    private func popLast() {
        if !path.isEmpty {
            path.removeLast()
        }
    }

    private static func hasArgument(_ flag: String) -> Bool {
        ProcessInfo.processInfo.arguments.contains(flag)
    }

    private static func stringArgument(_ key: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: key), index + 1 < args.count {
            return args[index + 1]
        }
        for arg in args where arg.hasPrefix("\(key)=") {
            return String(arg.dropFirst(key.count + 1))
        }
        return nil
    }
}
