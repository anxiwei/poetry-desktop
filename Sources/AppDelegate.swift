import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var store: PoemStore!
    private var desktop: DesktopController!
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private var rotationTimer: Timer?
    private let login = LoginItemController()
    private var clockObservers: [NSObjectProtocol] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        if let id = Bundle.main.bundleIdentifier,
           let other = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) {
            other.activate(options: [])
            NSApp.terminate(nil)
            return
        }
        do {
            guard let url = Bundle.main.url(forResource: "poems", withExtension: "json") else { throw LibraryError.emptyLibrary }
            store = PoemStore(poems: try Library.load(from: url))
        } catch {
            let alert = NSAlert()
            alert.messageText = "诗词库未能读取"
            alert.informativeText = error.localizedDescription
            alert.runModal()
            NSApp.terminate(nil)
            return
        }
        store.checkRotation()
        desktop = DesktopController(store: store)
        installStatusItem()
        store.onChange = { [weak self] in
            guard let self else { return }
            self.desktop.refresh()
            self.scheduleRotation()
            self.statusItem.button?.toolTip = "诗在桌面\n\(self.store.current.quote)"
        }
        scheduleRotation()
        for name in [Notification.Name.NSSystemTimeZoneDidChange, Notification.Name("NSSystemClockDidChangeNotification")] {
            clockObservers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.store.checkRotation(); self?.scheduleRotation() }
            })
        }
        let isFirstLaunch = !UserDefaults.standard.bool(forKey: "hasLaunched.v1")
        UserDefaults.standard.set(true, forKey: "hasLaunched.v1")
        if isFirstLaunch || CommandLine.arguments.contains("--settings") { showSettings() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) {
        rotationTimer?.invalidate()
        desktop?.close()
    }

    private func installStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: 28)
        if let button = statusItem.button {
            let image = NSImage(size: NSSize(width: 21, height: 21), flipped: false) { rect in
                let attrs: [NSAttributedString.Key: Any] = [.font: Typography.font(.brush, size: 19), .foregroundColor: NSColor.black]
                let text = "诗" as NSString
                let size = text.size(withAttributes: attrs)
                text.draw(at: NSPoint(x: (rect.width - size.width) / 2, y: (rect.height - size.height) / 2), withAttributes: attrs)
                return true
            }
            image.isTemplate = true
            button.image = image
            button.setAccessibilityLabel("诗在桌面")
            button.toolTip = "诗在桌面\n\(store.current.quote)"
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        rebuildMenu(menu)
    }

    func menuWillOpen(_ menu: NSMenu) { login.refresh(); rebuildMenu(menu) }
    private func rebuildMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        let quote = store.current.quote.replacingOccurrences(of: "\n", with: "")
        let header = NSMenuItem(title: quote.count > 28 ? String(quote.prefix(28)) + "…" : quote, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        let author = NSMenuItem(title: "\(store.current.author) ·《\(store.current.compactTitle)》", action: nil, keyEquivalent: "")
        author.isEnabled = false
        menu.addItem(author)
        menu.addItem(.separator())
        add("换一首", action: #selector(nextPoem), key: "n", to: menu)
        let prevItem = NSMenuItem(title: "上一首", action: #selector(previousPoem), keyEquivalent: "[")
        prevItem.target = self
        prevItem.isEnabled = store.canGoBack
        menu.addItem(prevItem)
        add(store.isFavorite ? "取消收藏" : "收藏这首诗", action: #selector(toggleFavorite), to: menu)
        add("不再显示这首", action: #selector(hideCurrentPoem), to: menu)
        add("复制诗句", action: #selector(copyPoem), to: menu)
        let scopeItem = NSMenuItem(title: "轮换诗库：\(store.preferences.scope.name)", action: nil, keyEquivalent: "")
        let scopeMenu = NSMenu()
        for scope in ReadingScope.allCases {
            let item = NSMenuItem(title: "\(scope.name) · \(store.count(in: scope)) 首", action: #selector(changeReadingScope(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = scope.rawValue
            item.state = store.preferences.scope == scope ? .on : .off
            scopeMenu.addItem(item)
        }
        scopeItem.submenu = scopeMenu
        menu.addItem(scopeItem)
        menu.addItem(.separator())
        add("桌面设置与诗库…", action: #selector(showSettings), key: ",", to: menu)
        let atmosphereItem = NSMenuItem(title: "壁纸随诗意变化", action: #selector(toggleAtmosphere), keyEquivalent: "")
        atmosphereItem.target = self
        atmosphereItem.state = store.preferences.adaptsAtmosphere ? .on : .off
        menu.addItem(atmosphereItem)
        add(store.preferences.paused ? "继续自动换诗" : "暂停自动换诗", action: #selector(togglePause), to: menu)
        add(store.preferences.visible ? "隐藏桌面显示" : "显示在桌面", action: #selector(toggleVisible), to: menu)
        add("导出当前壁纸…", action: #selector(exportWallpaper), to: menu)
        menu.addItem(.separator())
        add("退出诗在桌面", action: #selector(quit), key: "q", to: menu)
    }
    private func add(_ title: String, action: Selector, key: String = "", to menu: NSMenu) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
    }

    private func scheduleRotation() {
        rotationTimer?.invalidate()
        rotationTimer = nil
        guard !store.preferences.paused,
              let next = store.preferences.rotation.nextDate(after: store.preferences.lastChange) else { return }
        let timer = Timer(fire: max(next, Date().addingTimeInterval(1)), interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.store.checkRotation()
                self.scheduleRotation()
            }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        rotationTimer = timer
    }

    @objc private func nextPoem() { store.next() }
    @objc private func previousPoem() { store.previous() }
    @objc private func hideCurrentPoem() { store.toggleHidden() }
    @objc private func changeReadingScope(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let scope = ReadingScope(rawValue: raw) else { return }
        store.setReadingScope(scope)
    }
    @objc private func toggleFavorite() { store.toggleFavorite() }
    @objc private func copyPoem() { store.copyCurrent() }
    @objc private func togglePause() { store.preferences.paused.toggle() }
    @objc private func toggleVisible() { store.preferences.visible.toggle() }
    @objc private func toggleAtmosphere() {
        var updated = store.preferences
        updated.followsPoem = !updated.adaptsAtmosphere
        if updated.adaptsAtmosphere { updated.mode = .artwork }
        store.preferences = updated
    }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc func showSettings() {
        guard store != nil else { return }
        login.refresh()
        if settingsWindow == nil {
            let view = SettingsView(store: store, login: login, onExport: { [weak self] in self?.exportWallpaper() })
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 720), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            window.title = "诗在桌面"
            window.titlebarAppearsTransparent = true
            window.backgroundColor = NSColor(hex: "F8F7F3")
            window.isReleasedWhenClosed = false
            window.minSize = NSSize(width: 980, height: 710)
            window.contentView = NSHostingView(rootView: view)
            window.center()
            settingsWindow = window
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func exportWallpaper() {
        guard let screen = NSScreen.screens.first else { return }
        let panel = NSSavePanel()
        panel.title = "保存这一刻的诗意"
        panel.nameFieldStringValue = "诗在桌面-\(store.current.title).png"
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true
        let finish: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            let canvas = PoemCanvas(poem: self.store.current, preferences: self.store.preferences)
            if self.store.preferences.mode == .overlay, let wallpaperURL = NSWorkspace.shared.desktopImageURL(for: screen) {
                canvas.previewWallpaper = NSImage(contentsOf: wallpaperURL)
            }
            do {
                guard let data = canvas.png(size: screen.frame.size, scale: screen.backingScaleFactor) else {
                    throw NSError(domain: "PoetryDesktop", code: 1, userInfo: [NSLocalizedDescriptionKey: "画面生成失败，请重试。"])
                }
                try data.write(to: url, options: .atomic)
            } catch {
                let alert = NSAlert()
                alert.messageText = "壁纸未能保存"
                alert.informativeText = error.localizedDescription
                alert.runModal()
            }
        }
        if let window = settingsWindow, window.isVisible { panel.beginSheetModal(for: window, completionHandler: finish) }
        else { NSApp.activate(ignoringOtherApps: true); finish(panel.runModal()) }
    }
}
