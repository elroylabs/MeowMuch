import Combine
import Foundation
import IOKit.ps

/// The state of the Mac's battery.
struct BatteryReading: Equatable {
    /// 0 to 100.
    var level: Int
    var isPluggedIn: Bool

    /// Nil on Macs without a battery. Needs no permission.
    static func current() -> BatteryReading? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            // Skip anything else with a battery, such as a UPS.
            guard let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let charge = details[kIOPSCurrentCapacityKey] as? Int,
                  let full = details[kIOPSMaxCapacityKey] as? Int, full > 0 else { continue }
            return BatteryReading(
                level: Int((Double(charge) / Double(full) * 100).rounded()),
                isPluggedIn: details[kIOPSPowerSourceStateKey] as? String != kIOPSBatteryPowerValue)
        }
        return nil
    }
}

/// Notices when the charger is plugged in or out, and flashes the island's outline every few
/// seconds while the battery needs charging.
@MainActor
final class BatteryMonitor: ObservableObject {
    static let secondsBetweenFlashes: TimeInterval = 5
    /// How long the charger notice stays beside the notch.
    static let chargerNoticeDuration: TimeInterval = 4
    /// What you can choose in Settings.
    static let warningLevels = 5...50

    /// Goes up by one for each flash.
    @Published private(set) var flashCount = 0

    /// Whether the charger was just plugged in or out, so there's a notice to show.
    @Published private(set) var showsChargerNotice = false
    @Published private(set) var reading: BatteryReading?

    /// Whether to show that notice at all.
    @Published var announcesCharger: Bool {
        didSet {
            UserDefaults.standard.set(announcesCharger, forKey: SettingsKey.chargerNotice)
            if !announcesCharger { hideChargerNotice() }
        }
    }

    /// Whether to warn about a low battery. Off until you turn it on.
    @Published var warnsWhenLow: Bool {
        didSet {
            UserDefaults.standard.set(warnsWhenLow, forKey: SettingsKey.batteryWarning)
            update()
        }
    }

    /// Warn at this battery percentage and below.
    @Published var warningLevel: Int {
        didSet {
            UserDefaults.standard.set(warningLevel, forKey: SettingsKey.batteryWarningLevel)
            update()
        }
    }

    let hasBattery: Bool

    private let read: () -> BatteryReading?
    private var powerSource: CFRunLoopSource?
    private var timer: Timer?
    private var noticeTask: Task<Void, Never>?

    init(read: @escaping () -> BatteryReading? = BatteryReading.current) {
        self.read = read
        let reading = read()
        self.reading = reading
        hasBattery = reading != nil
        announcesCharger = UserDefaults.standard.object(forKey: SettingsKey.chargerNotice) as? Bool ?? true
        warnsWhenLow = UserDefaults.standard.bool(forKey: SettingsKey.batteryWarning)
        let saved = UserDefaults.standard.object(forKey: SettingsKey.batteryWarningLevel) as? Int ?? 20
        warningLevel = min(max(saved, Self.warningLevels.lowerBound), Self.warningLevels.upperBound)
    }

    var needsCharging: Bool {
        guard let reading, warnsWhenLow else { return false }
        return !reading.isPluggedIn && reading.level <= warningLevel
    }

    /// Asks macOS to say when the charge changes or the charger is plugged in or out.
    func start() {
        guard hasBattery, powerSource == nil else { return }
        let context = Unmanaged.passUnretained(self).toOpaque()
        powerSource = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let monitor = Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.refresh() }
        }, context)?.takeRetainedValue()
        if let powerSource { CFRunLoopAddSource(CFRunLoopGetMain(), powerSource, .commonModes) }
        refresh()
    }

    func stop() {
        if let powerSource { CFRunLoopSourceInvalidate(powerSource) }
        powerSource = nil
        timer?.invalidate()
        timer = nil
        hideChargerNotice()
    }

    func refresh() {
        let previous = reading
        let current = read()
        // macOS reports far more often than anything we show changes.
        if current != previous { reading = current }
        if let previous, let current, previous.isPluggedIn != current.isPluggedIn, announcesCharger {
            showChargerNotice()
        }
        update()
    }

    private func showChargerNotice() {
        showsChargerNotice = true
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.chargerNoticeDuration))
            guard !Task.isCancelled else { return }
            self?.showsChargerNotice = false
        }
    }

    private func hideChargerNotice() {
        noticeTask?.cancel()
        showsChargerNotice = false
    }

    /// Lights up the outline once.
    func flash() {
        flashCount += 1
    }

    private func update() {
        guard needsCharging else {
            timer?.invalidate()
            timer = nil
            return
        }
        guard timer == nil else { return }
        flash()
        let timer = Timer(timeInterval: Self.secondsBetweenFlashes, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.flash() }
        }
        timer.tolerance = 0.2
        // Common modes, so it keeps going while you drag a slider or open a menu.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
