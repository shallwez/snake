import SwiftUI
import AppKit

@main
struct NeonSnakeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 1280, minHeight: 800)
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unifiedCompact)
        .defaultSize(width: 1500, height: 1000)
        .commands {
            CommandMenu("游戏") {
                Button("开始 / 暂停") {
                    NotificationCenter.default.post(name: .toggleGame, object: nil)
                }
                .keyboardShortcut(.space, modifiers: [])

                Button("重新开始") {
                    NotificationCenter.default.post(name: .restartGame, object: nil)
                }
                .keyboardShortcut("r", modifiers: .command)
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?

    func applicationWillFinishLaunching(_ notification: Notification) {
        applyAppIcon()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        applyAppIcon()
        installMenuBarIcon()
    }

    private func applyAppIcon() {
        guard let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
              let image = NSImage(contentsOf: iconURL) else { return }
        image.isTemplate = false
        NSApplication.shared.applicationIconImage = image
    }

    private func installMenuBarIcon() {
        if statusItem == nil {
            statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        }

        guard let button = statusItem?.button else { return }
        button.image = menuBarImage()
        button.imagePosition = .imageOnly
        button.toolTip = "Neon Snake"

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "显示游戏", action: #selector(showGame), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "开始 / 暂停", action: #selector(toggleGame), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "重新开始", action: #selector(restartGame), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出 Neon Snake", action: #selector(quitGame), keyEquivalent: "q"))
        menu.items.forEach { $0.target = self }
        statusItem?.menu = menu
    }

    private func menuBarImage() -> NSImage {
        if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let source = NSImage(contentsOf: iconURL) {
            let image = NSImage(size: NSSize(width: 19, height: 19))
            image.lockFocus()
            source.draw(in: NSRect(x: 0, y: 0, width: 19, height: 19), from: .zero, operation: .sourceOver, fraction: 1)
            image.unlockFocus()
            image.isTemplate = false
            return image
        }
        return NSImage(systemSymbolName: "gamecontroller.fill", accessibilityDescription: "Neon Snake") ?? NSImage()
    }

    @objc private func showGame() {
        NSApplication.shared.activate(ignoringOtherApps: true)
        NSApplication.shared.windows.first?.makeKeyAndOrderFront(nil)
    }

    @objc private func toggleGame() {
        NotificationCenter.default.post(name: .toggleGame, object: nil)
        showGame()
    }

    @objc private func restartGame() {
        NotificationCenter.default.post(name: .restartGame, object: nil)
        showGame()
    }

    @objc private func quitGame() {
        NSApplication.shared.terminate(nil)
    }
}

extension Notification.Name {
    static let toggleGame = Notification.Name("NeonSnake.toggleGame")
    static let restartGame = Notification.Name("NeonSnake.restartGame")
}
