// Menu bar view of `aiusage --summary`. Build and install with ./install.sh
import AppKit
import Combine
import SwiftUI

struct Usage: Decodable { let rows: [Row]?; let error: String? }

final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { orderOut(nil) }
}

final class App: NSObject, NSApplicationDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let model = Model()
    var modeWatch: AnyCancellable?
    let panel = KeyPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                         backing: .buffered, defer: true)
    var host: NSHostingView<Panel>!

    func applicationDidFinishLaunching(_ n: Notification) {
        host = NSHostingView(rootView: Panel(model: model, refresh: { [weak self] in self?.refresh() },
                                             quit: { NSApp.terminate(nil) }))
        panel.contentView = host
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.sendAction(on: .leftMouseDown)
        // Close on a click in another app, or when another app comes forward.
        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.panel.orderOut(nil)
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(close), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        // @Published fires before the value changes, so redraw on the next turn.
        modeWatch = model.$showUsed.dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.drawTitle() }
        drawTitle()
        refresh()
        let t = Timer(timeInterval: 300, repeats: true) { [weak self] _ in self?.refresh() }
        t.tolerance = 30
        RunLoop.main.add(t, forMode: .common)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(refresh), name: NSWorkspace.didWakeNotification, object: nil)
    }

    @objc func close() { panel.orderOut(nil) }

    @objc func toggle() { panel.isVisible ? panel.orderOut(nil) : show() }

    // Opening the app again also shows the panel.
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool {
        show()
        return false
    }

    func show() {
        model.objectWillChange.send()  // recompute the reset countdowns
        layout()
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(nil)  // no focus ring on the buttons
        panel.invalidateShadow()
    }

    // Hang the panel under the status item, kept inside the screen.
    func layout() {
        guard let bar = item.button?.window else { return }
        host.layoutSubtreeIfNeeded()
        let size = host.fittingSize
        let screen = (bar.screen ?? NSScreen.main)?.visibleFrame ?? .zero
        let x = min(max(bar.frame.minX, screen.minX + 8), screen.maxX - size.width - 8)
        panel.setFrame(NSRect(x: x, y: bar.frame.minY - 6 - size.height,
                              width: size.width, height: size.height), display: true)
    }

    @objc func refresh() {
        if model.busy { return }
        model.busy = true
        DispatchQueue.global().async {
            var result: [String: Usage] = [:]
            var failure = "No data"
            let p = Process(), out = Pipe()
            p.executableURL = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".local/bin/aiusage")
            p.arguments = ["--summary"]
            p.standardOutput = out
            p.standardError = FileHandle.nullDevice
            do {
                try p.run()
                let data = out.fileHandleForReading.readDataToEndOfFile()
                p.waitUntilExit()
                result = try JSONDecoder().decode([String: Usage].self, from: data)
            } catch { failure = error.localizedDescription }
            DispatchQueue.main.async {
                for i in self.model.providers.indices {
                    let r = result[self.model.providers[i].name]
                    if let rows = r?.rows {
                        self.model.providers[i].rows = rows
                        self.model.providers[i].error = nil
                        self.model.updated = Date()
                    } else {
                        self.model.providers[i].error = r?.error ?? failure
                    }
                }
                self.model.busy = false
                self.drawTitle()
                if self.panel.isVisible { DispatchQueue.main.async { self.layout() } }
            }
        }
    }

    // Tightest account-wide window per provider; per-model limits are only in the menu.
    func drawTitle() {
        let size = NSFont.menuBarFont(ofSize: 0).pointSize
        let font = NSFont.monospacedDigitSystemFont(ofSize: size, weight: .regular)
        let s = NSMutableAttributedString()
        for p in model.providers {
            let left = p.rows.filter { !$0.scoped }.map(\.left).min()
            let text = (left.map { "\(Int(model.percent($0).rounded()))%" } ?? "–") + (p.error == nil ? "" : "!")
            var attrs: [NSAttributedString.Key: Any] = [.font: font]
            s.append(NSAttributedString(string: (s.length > 0 ? "   " : "") + p.name + " ", attributes: attrs))
            if let left, left <= 10 { attrs[.foregroundColor] = NSColor.systemRed }
            s.append(NSAttributedString(string: text, attributes: attrs))
        }
        item.button?.attributedTitle = s
    }
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
