import AppKit
import Carbon
import Combine
import ServiceManagement
import SwiftUI

@MainActor
final class StatusController: NSObject, NSPopoverDelegate {
    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private let store = CountdownStore()
    private var hotKeys: [HotKey] = []
    private var settingsWindow: NSWindow?
    private var ticker: Timer?
    private var observation: AnyCancellable?
    private var lastHourlyRefresh = Date()

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        if let button = statusItem.button {
            button.imagePosition = .imageLeading
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        let hosting = NSHostingController(
            rootView: CountdownsView(store: store, openSettings: { [weak self] in self?.showSettings() })
        )
        hosting.sizingOptions = [.preferredContentSize]
        popover.contentViewController = hosting

        hotKeys.append(HotKey(keyCode: UInt32(kVK_ANSI_K), modifiers: UInt32(cmdKey | optionKey), id: 1) { [weak self] in
            self?.togglePopover()
        })

        // Redraw the menu bar title whenever the store changes, and every second for the clock.
        observation = store.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async { self?.refreshTitle() }
        }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
        refreshTitle()

        runSnapshotIfRequested()
    }

    private func tick() {
        refreshTitle()
        if Date().timeIntervalSince(lastHourlyRefresh) > 3600 {
            lastHourlyRefresh = Date()
            store.refreshNotifications()
        }
    }

    // MARK: - Menu bar title

    private func refreshTitle() {
        guard let button = statusItem.button else { return }
        let now = Date()
        let countdown = store.menuBarCountdown(now)
        let style = store.menuBarStyle

        let showIcon = style != .emojiAndTime || countdown == nil
        button.image = showIcon ? NSImage(systemSymbolName: "hourglass", accessibilityDescription: "Till") : nil

        guard let countdown, style != .iconOnly else {
            button.attributedTitle = NSAttributedString(string: "")
            return
        }
        let time = countdown.isDone(now) ? "Done" : TimeText.short(countdown.remaining(now))
        let text = style == .emojiAndTime ? "\(countdown.emoji) \(time)" : " \(time)"
        button.attributedTitle = NSAttributedString(string: text, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .medium),
        ])
        button.toolTip = "\(countdown.title) · \(TimeText.date(countdown.target(after: now)))"
    }

    // MARK: - Status item

    @objc private func statusItemClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showMenu()
        } else {
            togglePopover()
        }
    }

    private func showMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: "Open Till  ⌥⌘K", action: #selector(menuOpen), keyEquivalent: "").target = self
        menu.addItem(withTitle: "New Countdown…", action: #selector(menuNew), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(menuSettings), keyEquivalent: ",").target = self
        let login = menu.addItem(withTitle: "Launch at Login", action: #selector(menuToggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Till", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuOpen() { showPopover() }
    @objc private func menuNew() { store.startNew(); showPopover() }
    @objc private func menuSettings() { showSettings() }
    @objc private func menuToggleLogin() {
        let enabled = SMAppService.mainApp.status == .enabled
        try? (enabled ? SMAppService.mainApp.unregister() : SMAppService.mainApp.register())
    }

    // MARK: - Popover

    private func togglePopover() {
        if popover.isShown { popover.performClose(nil) } else { showPopover() }
    }

    private func showPopover() {
        guard let button = statusItem.button else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp.activate(ignoringOtherApps: true)
        popover.contentViewController?.view.window?.makeKey()
        store.focusToken += 1
    }

    func popoverDidClose(_ notification: Notification) {
        // Closing mid-edit throws the unsaved draft away, like pressing Cancel.
        store.cancelDraft()
    }

    // MARK: - Settings

    private func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView],
                                  backing: .buffered, defer: false)
            window.title = "Till Settings"
            window.titlebarAppearsTransparent = true
            window.toolbarStyle = .unified
            window.contentViewController = NSHostingController(rootView: SettingsView(store: store))
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        popover.performClose(nil)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: - Layout snapshots (development aid, only when TILL_SNAPSHOT_DIR is set)

    private func runSnapshotIfRequested() {
        guard let dir = ProcessInfo.processInfo.environment["TILL_SNAPSHOT_DIR"] else { return }
        if ProcessInfo.processInfo.environment["TILL_DEMO"] != nil { runDemo(); return }
        // Popover windows can't be captured off-screen, so the same view goes into a plain window.
        let window = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: false)
        let hosting = NSHostingController(rootView: CountdownsView(store: store, openSettings: {}))
        hosting.sizingOptions = [.preferredContentSize]
        window.contentViewController = hosting
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
            window.orderFront(nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [self] in
                snapshot(window.contentView, to: "\(dir)/popover.png")
                store.startNew()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [self] in
                    snapshot(window.contentView, to: "\(dir)/editor.png")
                    // Back out of a new countdown, then edit and save an existing one; the editor must close both times.
                    let before = store.countdowns.count
                    store.cancelDraft()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [self] in
                        print("CHECK back closes editor: \(store.draft == nil), nothing added: \(store.countdowns.count == before)")
                        if let first = store.countdowns.first {
                            store.startEditing(first)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [self] in
                                snapshot(window.contentView, to: "\(dir)/edit.png")
                                print("CHECK edit opens: \(store.draft?.id == first.id), isNew: \(store.isNew)")
                                if let d = store.draft { store.commit(d) }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [self] in
                                    print("CHECK save closes editor: \(store.draft == nil), count unchanged: \(store.countdowns.count == before)")
                                }
                            }
                        }
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 6.5) { [self] in
                    window.orderOut(nil)
                    showSettings()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [self] in
                        snapshot(settingsWindow?.contentView, to: "\(dir)/settings.png")
                        NSApp.terminate(nil)
                    }
                }
            }
        }
    }

    /// Opens the real popover, editor and settings in turn (4 s each) so README screenshots can be taken with screencapture.
    private func runDemo() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [self] in
            showPopover()
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [self] in
                store.startNew()
                store.draft?.title = "Summer holiday"
                store.draft?.emoji = "🏖️"
                store.draft?.tint = .teal
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [self] in
                    store.cancelDraft()
                    showSettings()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 4) { NSApp.terminate(nil) }
                }
            }
        }
    }

    private func snapshot(_ view: NSView?, to path: String) {
        // Glass materials are composited by the window server, so they show up flat here.
        guard let view, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}
