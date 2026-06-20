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
    func applicationWillFinishLaunching(_ notification: Notification) {
        applyAppIcon()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        applyAppIcon()
    }

    private func applyAppIcon() {
        guard let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
              let image = NSImage(contentsOf: iconURL) else { return }
        image.isTemplate = false
        NSApplication.shared.applicationIconImage = image
    }

}

extension Notification.Name {
    static let toggleGame = Notification.Name("NeonSnake.toggleGame")
    static let restartGame = Notification.Name("NeonSnake.restartGame")
}
