import AppKit

final class DesktopWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class DesktopController {
    private(set) var windows: [DesktopWindow] = []
    private let store: PoemStore
    private var observers: [NSObjectProtocol] = []

    init(store: PoemStore) {
        self.store = store
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.rebuild() }
        })
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.store.checkRotation()
                    self?.refresh()
                }
            })
        }
        observers.append(DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        })
        rebuild()
    }

    func rebuild() {
        windows.forEach { $0.close() }
        windows.removeAll()
        let screens = store.preferences.allDisplays ? NSScreen.screens : Array(NSScreen.screens.prefix(1))
        for screen in screens {
            let window = DesktopWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false, screen: screen)
            window.setFrame(screen.frame, display: false)
            window.title = "诗在桌面 · \(screen.localizedName)"
            window.isReleasedWhenClosed = false
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hasShadow = false
            window.ignoresMouseEvents = true
            window.isExcludedFromWindowsMenu = true
            window.hidesOnDeactivate = false
            window.animationBehavior = .none
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.contentView = PoemCanvas(poem: store.current, preferences: store.preferences)
            windows.append(window)
        }
        refresh()
    }

    func refresh() {
        let expectedCount = store.preferences.allDisplays ? NSScreen.screens.count : min(1, NSScreen.screens.count)
        if windows.count != expectedCount { rebuild(); return }
        for window in windows {
            guard let canvas = window.contentView as? PoemCanvas else { continue }
            canvas.poem = store.current
            canvas.preferences = store.preferences
            canvas.needsDisplay = true
            if store.preferences.visible { window.orderFrontRegardless() }
            else { window.orderOut(nil) }
        }
    }

    func close() { windows.forEach { $0.close() }; windows.removeAll() }
}
