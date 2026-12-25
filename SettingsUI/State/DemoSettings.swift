import AppKit
import Observation
import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Follow System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    @MainActor
    func apply() {
        switch self {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

enum DisplayScreenOption: String, CaseIterable, Identifiable {
    case mouse
    case activeWindow
    case primary

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mouse: return "Mouse"
        case .activeWindow: return "Active Window"
        case .primary: return "Primary"
        }
    }
}

enum UpdateChannel: String, CaseIterable, Identifiable {
    case stable
    case beta

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stable: return "Stable"
        case .beta: return "Beta"
        }
    }
}

enum UpdateStatus: Equatable {
    case upToDate
    case checking
    case updateAvailable(version: String)
    case downloading(version: String, received: UInt64, expected: UInt64)
    case extracting(version: String, progress: Double)
    case readyToInstall(version: String)
    case installing
    case error(String)
}

enum RetentionPeriod: Int, CaseIterable, Identifiable {
    case oneDay = 1
    case oneWeek = 7
    case oneMonth = 30
    case threeMonths = 90
    case oneYear = 365
    case forever = 0

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .oneDay: return "1 Day"
        case .oneWeek: return "1 Week"
        case .oneMonth: return "1 Month"
        case .threeMonths: return "3 Months"
        case .oneYear: return "1 Year"
        case .forever: return "Forever"
        }
    }

    /// Larger rank retains more data; lowering rank triggers a confirmation dialog.
    var rank: Int {
        switch self {
        case .oneDay: return 0
        case .oneWeek: return 1
        case .oneMonth: return 2
        case .threeMonths: return 3
        case .oneYear: return 4
        case .forever: return 5
        }
    }
}

struct StorageBreakdown: Equatable {
    let mediaBytes: Int64
    let databaseBytes: Int64
    let itemCount: Int

    static let sample = StorageBreakdown(
        mediaBytes: 148 * 1024 * 1024,
        databaseBytes: 42 * 1024 * 1024,
        itemCount: 1_284
    )

    static let empty = StorageBreakdown(mediaBytes: 0, databaseBytes: 0, itemCount: 0)
}

enum DataIndexState: Equatable {
    case populated
    case empty
    case restoring
}

@MainActor
@Observable
final class DemoSettings {
    var launchAtLogin = false
    var showMenuBarIcon = true
    var animateMenuBarIcon = true
    var displayScreen: DisplayScreenOption = .mouse

    var appearance: AppAppearance = .system {
        didSet { appearance.apply() }
    }
    var soundEffectsEnabled = true
    var soundVolume: Double = 0.5
    var notificationsEnabled = true

    var retention: RetentionPeriod = .threeMonths
    var storage: StorageBreakdown = .sample
    var dataState: DataIndexState = .populated

    var ignoredApps: [String] = [
        "com.apple.keychainaccess",
        "com.apple.Passwords",
    ]

    // Simulated update controller so every banner state and button style is interactive.
    var updateChannel: UpdateChannel = .stable
    var updateStatus: UpdateStatus = .upToDate
    var lastUpdateCheckDate: Date? = Date()
    var automaticallyChecksForUpdates = true
    var automaticallyDownloadsUpdates = false

    @ObservationIgnored private var updateTask: Task<Void, Never>?
    @ObservationIgnored private var restoreTask: Task<Void, Never>?

    var currentVersionString: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    func checkForUpdates() {
        updateTask?.cancel()
        updateStatus = .checking
        updateTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(750))
            guard let self, !Task.isCancelled else { return }
            self.lastUpdateCheckDate = Date()
            self.updateStatus = .updateAvailable(version: "1.1.0")
        }
    }

    func installAvailableUpdate() {
        updateTask?.cancel()
        switch updateStatus {
        case .updateAvailable(let version):
            let total: UInt64 = 18_400_000
            updateStatus = .downloading(version: version, received: 0, expected: total)
            updateTask = Task { [weak self] in
                let steps = 12
                for step in 1...steps {
                    try? await Task.sleep(for: .milliseconds(90))
                    guard let self, !Task.isCancelled else { return }
                    let received = total * UInt64(step) / UInt64(steps)
                    self.updateStatus = .downloading(version: version, received: received, expected: total)
                }
                guard let self, !Task.isCancelled else { return }
                self.updateStatus = .extracting(version: version, progress: 0.45)
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else { return }
                self.updateStatus = .extracting(version: version, progress: 1.0)
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                self.updateStatus = .readyToInstall(version: version)
            }
        case .readyToInstall:
            updateStatus = .installing
            updateTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(700))
                guard let self, !Task.isCancelled else { return }
                self.lastUpdateCheckDate = Date()
                self.updateStatus = .upToDate
            }
        default:
            break
        }
    }

    func cancelUpdateOperation() {
        updateTask?.cancel()
        updateTask = nil
        updateStatus = .upToDate
    }

    func dismissAvailableUpdate() {
        updateTask?.cancel()
        updateTask = nil
        updateStatus = .upToDate
    }

    func clearStorageData() {
        restoreTask?.cancel()
        storage = .empty
        dataState = .empty
    }

    func restoreSampleData() {
        restoreTask?.cancel()
        dataState = .restoring
        restoreTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(750))
            guard let self, !Task.isCancelled else { return }
            self.storage = .sample
            self.dataState = .populated
        }
    }
}
