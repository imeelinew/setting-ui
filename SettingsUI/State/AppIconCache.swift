import AppKit
import Synchronization

enum AppIconCache {
    private final class Box<T>: @unchecked Sendable {
        let value: T
        init(_ value: T) { self.value = value }
    }

    private static let displayPixel: CGFloat = 48
    private static let cache: Box<NSCache<NSString, NSImage>> = {
        let c = NSCache<NSString, NSImage>()
        c.totalCostLimit = 16 * 1024 * 1024
        return Box(c)
    }()
    private static let appURLCache = Mutex<[String: URL?]>([:])

    static func applicationURL(forBundleIdentifier bundleID: String) -> URL? {
        if let hit = appURLCache.withLock({ $0[bundleID] }) { return hit }
        let resolved = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        appURLCache.withLock { $0[bundleID] = resolved }
        return resolved
    }

    static func icon(forFile path: String, size: CGFloat = displayPixel) -> NSImage {
        let key = "\(path)#\(size)" as NSString
        if let cached = cache.value.object(forKey: key) { return cached }
        let (image, cost) = downsampled(NSWorkspace.shared.icon(forFile: path), size: size)
        cache.value.setObject(image, forKey: key, cost: cost)
        return image
    }

    private static func downsampled(_ source: NSImage, size: CGFloat) -> (NSImage, Int) {
        let pixels = Int(size * 2)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0
        ) else {
            return (source, Int(size * size * 4))
        }
        rep.size = NSSize(width: size, height: size)
        guard let context = NSGraphicsContext(bitmapImageRep: rep) else {
            return (source, Int(size * size * 4))
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        source.draw(in: NSRect(origin: .zero, size: rep.size))
        NSGraphicsContext.restoreGraphicsState()
        let image = NSImage(size: rep.size)
        image.addRepresentation(rep)
        return (image, rep.bytesPerRow * rep.pixelsHigh)
    }
}
