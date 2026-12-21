import AppKit
import IOKit.ps
import ServiceManagement
import notify

// Fully event-driven: no timers, no polling. powerd pushes a notification whenever the
// battery reports new data (roughly every minute on battery), and we just re-read it.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var lastTitle = ""
    private var notifyToken: Int32 = 0

    func applicationDidFinishLaunching(_ note: Notification) {
        item.button?.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)

        let menu = NSMenu()
        let login = NSMenuItem(title: "Launch at Login", action: #selector(toggleLogin(_:)), keyEquivalent: "")
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu

        let ctx = Unmanaged.passUnretained(self).toOpaque()
        if let src = IOPSNotificationCreateRunLoopSource({ ctx in
            Unmanaged<AppDelegate>.fromOpaque(ctx!).takeUnretainedValue().refresh()
        }, ctx)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), src, .defaultMode)
        }
        // Separate notification posted when only the time estimate changes.
        notify_register_dispatch(kIOPSTimeRemainingNotificationKey, &notifyToken, .main) { [weak self] _ in
            self?.refresh()
        }

        refresh()
    }

    private func refresh() {
        let title = Self.currentTitle()
        guard title != lastTitle else { return }
        lastTitle = title
        guard let button = item.button else { return }
        button.title = title
        // Fixed width hugging the text, instead of variableLength's built-in side padding.
        item.length = ceil(button.attributedTitle.size().width) + 2
    }

    private static func currentTitle() -> String {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef],
              let battery = list.lazy
                .compactMap({ IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] })
                .first(where: { $0[kIOPSTypeKey] as? String == kIOPSInternalBatteryType })
        else { return "No battery" }

        if battery[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue {
            return format(minutes: battery[kIOPSTimeToEmptyKey] as? Int) ?? "…"
        }
        if battery[kIOPSIsChargingKey] as? Bool == true,
           let full = format(minutes: battery[kIOPSTimeToFullChargeKey] as? Int) {
            return "⚡︎\(full)" // U+FE0E: monochrome text glyph, much narrower than the emoji
        }
        return "⚡︎"
    }

    // IOKit reports -1 while it's still calculating.
    private static func format(minutes: Int?) -> String? {
        guard let m = minutes, m >= 0 else { return nil }
        return "\(m / 60):\(String(format: "%02d", m % 60))"
    }

    @objc private func toggleLogin(_ sender: NSMenuItem) {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            NSLog("Launch at Login failed: \(error)")
        }
        sender.state = service.status == .enabled ? .on : .off
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
