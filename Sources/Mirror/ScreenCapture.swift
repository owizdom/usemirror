import Foundation
import ScreenCaptureKit
import AppKit
import CoreGraphics
import CoreVideo

enum ScreenCaptureError: Error, LocalizedError {
    case noDisplay
    case captureFailure(String)
    case permissionDenied

    var errorDescription: String? {
        switch self {
        case .noDisplay: return "no display available"
        case .captureFailure(let msg): return "capture failed: \(msg)"
        case .permissionDenied: return "screen recording permission denied"
        }
    }
}

enum ScreenCapture {
    /// Captures the display where the mouse cursor currently is, or the main display.
    static func captureCurrentDisplay() async throws -> NSImage {
        let content: SCShareableContent
        do {
            content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        } catch {
            throw ScreenCaptureError.permissionDenied
        }

        guard let display = pickDisplay(from: content.displays) else {
            throw ScreenCaptureError.noDisplay
        }

        let filter = SCContentFilter(display: display, excludingWindows: [])
        let config = SCStreamConfiguration()
        config.width = display.width
        config.height = display.height
        config.showsCursor = false
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.queueDepth = 5

        do {
            let cgImage = try await SCScreenshotManager.captureImage(
                contentFilter: filter,
                configuration: config
            )
            let size = NSSize(width: cgImage.width, height: cgImage.height)
            return NSImage(cgImage: cgImage, size: size)
        } catch {
            throw ScreenCaptureError.captureFailure(error.localizedDescription)
        }
    }

    /// Picks the display the mouse is currently on, falling back to the first one.
    private static func pickDisplay(from displays: [SCDisplay]) -> SCDisplay? {
        guard !displays.isEmpty else { return nil }
        let mouse = NSEvent.mouseLocation
        // NSEvent.mouseLocation: origin bottom-left of main screen.
        // NSScreen.frame: same coordinate space.
        // SCDisplay.frame: top-left origin in CG coords.
        // Easiest reliable mapping: match against NSScreen by displayID.
        let screens = NSScreen.screens
        for screen in screens {
            if NSMouseInRect(mouse, screen.frame, false) {
                let screenID = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
                if let screenID = screenID,
                   let match = displays.first(where: { $0.displayID == screenID }) {
                    return match
                }
            }
        }
        return displays.first
    }

    /// Encodes an NSImage as base64 PNG data for the Anthropic API.
    static func encodeAsBase64PNG(_ image: NSImage) -> String? {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            return nil
        }
        return png.base64EncodedString()
    }
}
