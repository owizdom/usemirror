import AppKit
import SwiftUI

final class ChatWindowController {
    static let shared = ChatWindowController()
    private var window: NSPanel?

    func toggle() {
        if let win = window, win.isVisible {
            win.orderOut(nil)
        } else {
            show()
        }
    }

    func show() {
        if window == nil {
            create()
        }
        positionNearCursor()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func create() {
        let view = ChatView()
        let hosting = NSHostingController(rootView: view)
        hosting.view.frame = NSRect(x: 0, y: 0, width: 400, height: 560)

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 560),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.contentViewController = hosting
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.hidesOnDeactivate = false
        panel.minSize = NSSize(width: 360, height: 420)

        window = panel
    }

    private func positionNearCursor() {
        guard let panel = window else { return }
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main else {
            return
        }
        let panelSize = panel.frame.size
        var origin = NSPoint(
            x: mouse.x + 16,
            y: mouse.y - panelSize.height - 16
        )
        // Clamp to screen
        let visible = screen.visibleFrame
        origin.x = max(visible.minX + 8, min(origin.x, visible.maxX - panelSize.width - 8))
        origin.y = max(visible.minY + 8, min(origin.y, visible.maxY - panelSize.height - 8))
        panel.setFrameOrigin(origin)
    }
}
