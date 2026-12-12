import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let popover = NSPopover()
    private var statusItem: NSStatusItem?
    private var model: TaskListModel?
    private var localMonitor: Any?
    private var outsideClickMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        // Xcode launches the debug executable to render its Canvas.
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" { return }
        #endif
        NSApp.setActivationPolicy(.accessory)
        let store = TaskStore(fileURL: Self.tasksFile)
        let model = TaskListModel(store: store)
        self.model = model
        let host = NSHostingController(rootView: PopoverView(model: model) { NSApp.terminate(nil) })
        host.sizingOptions = [.preferredContentSize]
        popover.contentViewController = host
        popover.behavior = .applicationDefined
        popover.animates = false
        popover.delegate = self

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(statusClicked(_:))
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        item.button?.imagePosition = .imageOnly
        statusItem = item
        model.onCountChange = { [weak self] count in self?.updateCounter(count) }
        updateCounter(model.tasks.count)
    }

    private static var tasksFile: URL {
        let arguments = ProcessInfo.processInfo.arguments
        if let flag = arguments.firstIndex(of: "--data-dir"), arguments.indices.contains(flag + 1) {
            return URL(fileURLWithPath: arguments[flag + 1], isDirectory: true).appendingPathComponent("tasks.json")
        }

        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DontForgetMe", isDirectory: true)
            .appendingPathComponent("tasks.json")
    }

    private func updateCounter(_ count: Int) {
        guard let button = statusItem?.button else { return }
        button.image = CounterArtwork.image(for: count)
        let description = "Don't Forget Me · 남은 할 일 \(count)개"
        button.toolTip = description
        button.setAccessibilityLabel(description)
    }

    @objc private func statusClicked(_ button: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            popover.close()
            let menu = NSMenu()
            let quit = NSMenuItem(title: "turn off", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            quit.target = NSApp
            menu.addItem(quit)
            statusItem?.menu = menu
            button.performClick(nil)
            statusItem?.menu = nil
        } else if popover.isShown {
            popover.close()
        } else {
            showPopover(from: button)
        }
    }

    private func showPopover(from button: NSStatusBarButton) {
        NSApp.activate(ignoringOtherApps: true)
        if let controller = popover.contentViewController {
            let size = controller.view.fittingSize
            popover.contentSize = NSSize(width: PopoverView.width, height: max(100, size.height))
        }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        guard popover.isShown else { return }
        button.highlight(true)
        popover.contentViewController?.view.window?.makeKey()
        observeDismissal()
    }

    private func observeDismissal() {
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
        // Keep clicks on the status button out of auto-dismissal so that a
        // second click closes the popover without immediately reopening it.
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: clicks.union(.keyDown)) { [weak self] event in
            guard let self else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53 {
                    if self.model?.editingID != nil {
                        if let editor = event.window?.firstResponder as? NSTextView, editor.hasMarkedText() {
                            return event
                        }
                        self.model?.cancelEdit()
                        return nil
                    }
                    self.popover.close()
                    return nil
                }
                return event
            }
            let popoverWindow = self.popover.contentViewController?.view.window
            let statusWindow = self.statusItem?.button?.window
            if event.window !== popoverWindow && event.window !== statusWindow {
                self.popover.close()
            }
            return event
        }
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
            self?.popover.close()
        }
    }

    func popoverDidClose(_ notification: Notification) {
        model?.cancelEdit()
        statusItem?.button?.highlight(false)
        removeDismissalMonitors()
    }

    func applicationWillTerminate(_ notification: Notification) {
        removeDismissalMonitors()
    }

    private func removeDismissalMonitors() {
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
            self.outsideClickMonitor = nil
        }
    }
}

@main
enum DontForgetMeApp {
    @MainActor
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }
}
