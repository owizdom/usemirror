#!/usr/bin/env swift

import AppKit
import Foundation
import CoreGraphics

let projectDir = "/Users/Apple/Desktop/mirror"
let distDir = "\(projectDir)/dist"
let iconsetDir = "\(distDir)/AppIcon.iconset"
let icnsPath = "\(distDir)/AppIcon.icns"

try? FileManager.default.removeItem(atPath: iconsetDir)
try FileManager.default.createDirectory(atPath: distDir, withIntermediateDirectories: true)
try FileManager.default.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)

let sizes: [(px: Int, name: String)] = [
    (16, "16x16"),
    (32, "16x16@2x"),
    (32, "32x32"),
    (64, "32x32@2x"),
    (128, "128x128"),
    (256, "128x128@2x"),
    (256, "256x256"),
    (512, "256x256@2x"),
    (512, "512x512"),
    (1024, "512x512@2x"),
]

func makeIcon(size: Int) -> Data? {
    let s = CGFloat(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    // Background: rounded square with deep blue/purple gradient
    let cornerRadius = s * 0.22
    let bgPath = CGPath(
        roundedRect: CGRect(x: 0, y: 0, width: s, height: s),
        cornerWidth: cornerRadius,
        cornerHeight: cornerRadius,
        transform: nil
    )

    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let colors = [
        CGColor(srgbRed: 0.07, green: 0.08, blue: 0.14, alpha: 1.0),
        CGColor(srgbRed: 0.16, green: 0.16, blue: 0.32, alpha: 1.0),
    ] as CFArray
    let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: s, y: s), options: [])

    ctx.restoreGState()

    // Draw the SF Symbol "eye.fill" in white
    let symbolConfig = NSImage.SymbolConfiguration(pointSize: s * 0.46, weight: .semibold)
    guard let symbol = NSImage(systemSymbolName: "eye.fill", accessibilityDescription: nil)?
        .withSymbolConfiguration(symbolConfig) else { return nil }

    let tintedSize = symbol.size
    let tinted = NSImage(size: tintedSize, flipped: false) { rect in
        NSColor.white.set()
        rect.fill()
        symbol.draw(in: rect, from: .zero, operation: .destinationIn, fraction: 1.0)
        return true
    }

    let symbolDrawRect = CGRect(
        x: (s - tintedSize.width) / 2,
        y: (s - tintedSize.height) / 2,
        width: tintedSize.width,
        height: tintedSize.height
    )

    let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx
    tinted.draw(in: symbolDrawRect)
    NSGraphicsContext.restoreGraphicsState()

    guard let cgImage = ctx.makeImage() else { return nil }
    let bitmap = NSBitmapImageRep(cgImage: cgImage)
    return bitmap.representation(using: .png, properties: [:])
}

for (px, name) in sizes {
    if let data = makeIcon(size: px) {
        let url = URL(fileURLWithPath: "\(iconsetDir)/icon_\(name).png")
        try data.write(to: url)
        print("wrote icon_\(name).png (\(px)px)")
    } else {
        print("FAILED: \(name)")
        exit(1)
    }
}

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetDir, "-o", icnsPath]
try process.run()
process.waitUntilExit()

if process.terminationStatus == 0 {
    print("→ \(icnsPath)")
    try? FileManager.default.removeItem(atPath: iconsetDir)
} else {
    print("iconutil failed")
    exit(1)
}
