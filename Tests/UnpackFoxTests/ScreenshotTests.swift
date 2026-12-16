import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
import XCTest
@testable import UnpackFox

/// README için ekran görüntüleri ve GIF üretir. Normal test çalıştırmasında atlanır.
/// Kullanım: UNPACKFOX_SCREENSHOTS=docs/screenshots swift test --filter ScreenshotTests
@MainActor
final class ScreenshotTests: XCTestCase {
    func testGenerateScreenshots() throws {
        guard let outPath = ProcessInfo.processInfo.environment["UNPACKFOX_SCREENSHOTS"] else {
            throw XCTSkip("UNPACKFOX_SCREENSHOTS ayarlı değil")
        }
        setlocale(LC_CTYPE, "UTF-8")
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        let out = URL(fileURLWithPath: outPath, isDirectory: true)
        // Çeviriler: test paketi uygulama paketi olmadığı için projenin Resources klasöründen
        AppLanguage.resourcesDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")
        defer { AppLanguage.resourcesDirectory = nil; BrowserModel.pathDisplayRewrite = nil }
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let oldLanguage = UserDefaults.standard.string(forKey: AppLanguage.defaultsKey)
        defer { UserDefaults.standard.set(oldLanguage, forKey: AppLanguage.defaultsKey) }

        for lang in ["en", "tr"] {
            AppLanguage.set(lang)
            names = lang == "tr" ? trNames : enNames
            let demo = try makeDemoFolder()
            let demoPath = demo.path
            BrowserModel.pathDisplayRewrite = { $0.replacingOccurrences(of: demoPath, with: "~/Desktop") }
            defer { try? FileManager.default.removeItem(at: demo.deletingLastPathComponent()) }
            var frames: [NSImage] = []

            let model = BrowserModel()
            model.navigate(to: .folder(demo))
            let archive = demo.appendingPathComponent(n("Tatil Fotoğrafları") + " 2026.rar")
            model.selection = [archive.path]
            let main = MainView(model: model).environmentObject(OpenRouter.shared)
            let mainSize = CGSize(width: 980, height: 600)

            frames.append(try snapshot(main, size: mainSize, title: "UnpackFox"))
            try save(frames.last!, out.appendingPathComponent("\(lang)-1-folder.png"))

            model.openArchive(archive)
            try wait { if case .archive = model.location { return true }; return false }
            frames.append(try snapshot(main, size: mainSize, title: archive.lastPathComponent))
            try save(frames.last!, out.appendingPathComponent("\(lang)-2-archive.png"))

            if case .archive(let u, _) = model.location {
                model.navigate(to: .archive(u, inner: n("Fotoğraflar")))
                model.selection = []
            }
            frames.append(try snapshot(main, size: mainSize, title: archive.lastPathComponent))

            let wizard = WizardSheet(model: model).appLanguage()
            frames.append(try onWindow(snapshot(wizard, size: CGSize(width: 620, height: 440), title: L("Sihirbaz")), size: mainSize))
            try save(frames.last!, out.appendingPathComponent("\(lang)-3-wizard.png"))

            var op = Operation(title: L("%@ çıkartılıyor", archive.lastPathComponent))
            op.fraction = 0.62
            op.current = n("Fotoğraflar") + "/Kapadokya-balon.jpg"
            frames.append(try onWindow(snapshot(ProgressSheet(operation: op).appLanguage(), size: CGSize(width: 460, height: 160),
                                                title: nil), size: mainSize))

            frames.append(try onWindow(snapshot(SettingsView(), size: CGSize(width: 500, height: 560), title: L("Ayarlar")), size: mainSize))
            try save(frames.last!, out.appendingPathComponent("\(lang)-4-settings.png"))

            try writeGIF(frames, to: out.appendingPathComponent("unpackfox-\(lang).gif"), width: 760)
        }
    }

    // MARK: Örnek veriler

    private var names: [String: String] = [:]
    private let trNames: [String: String] = [:]
    private let enNames = ["Tatil Fotoğrafları": "Holiday Photos", "Fotoğraflar": "Photos", "Belgeler": "Documents",
                           "Projeler": "Projects", "ucak-bileti.pdf": "flight-ticket.pdf", "otel-rezervasyonu.pdf": "hotel-booking.pdf",
                           "gezi-plani.xlsx": "trip-plan.xlsx", "notlar.txt": "notes.txt", "Proje Kaynakları.7z": "Project Sources.7z",
                           "Sunum.key": "Presentation.key", "Fatura-Aralık.pdf": "Invoice-December.pdf"]
    private func n(_ key: String) -> String { names[key] ?? key }

    private func makeDemoFolder() throws -> URL {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("unpackfox-shots-\(UUID().uuidString)")
        let desk = root.appendingPathComponent("Desktop")
        let src = root.appendingPathComponent("src")
        try fm.createDirectory(at: desk, withIntermediateDirectories: true)
        func file(_ path: String, _ size: Int) throws {
            let url = src.appendingPathComponent(path)
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            var data = Data(count: size)
            data.withUnsafeMutableBytes { (p: UnsafeMutableRawBufferPointer) -> Void in for i in stride(from: 0, to: size, by: 97) { p[i] = UInt8(truncatingIfNeeded: i &* 31) } }
            try data.write(to: url)
        }
        let photos = n("Fotoğraflar"), docs = n("Belgeler")
        for (n, s) in [("Kapadokya-balon.jpg", 4_812_000), ("Efes-antik-kent.jpg", 3_940_000), ("Pamukkale.jpg", 5_210_000),
                       ("Bodrum-gun-batimi.jpg", 2_870_000), ("Galata-kulesi.heic", 2_140_000), ("Kas-plaj.jpg", 3_330_000)] {
            try file("\(photos)/\(n)", s)
        }
        try file("\(photos)/Video/drone-2026.mov", 18_400_000)
        try file("\(docs)/\(n("ucak-bileti.pdf"))", 284_000)
        try file("\(docs)/\(n("otel-rezervasyonu.pdf"))", 196_000)
        try file("\(docs)/\(n("gezi-plani.xlsx"))", 58_000)
        try file(n("notlar.txt"), 4_200)
        let zip = desk.appendingPathComponent(n("Tatil Fotoğrafları") + " 2026.rar")
        // Örnek RAR5 arşivi (UnpackFox RAR oluşturmaz; testlerdeki RarFixture ile elle üretilir)
        var files: [RarFixture.File] = []
        for case let rel as String in fm.enumerator(atPath: src.path)! {
            var isDir: ObjCBool = false
            let url = src.appendingPathComponent(rel)
            fm.fileExists(atPath: url.path, isDirectory: &isDir)
            files.append(RarFixture.File(name: rel, data: isDir.boolValue ? Data() : try Data(contentsOf: url), isDir: isDir.boolValue))
        }
        try RarFixture.rar5(files).write(to: zip)
        // Klasör görünümünde yanında birkaç dosya daha olsun
        for (n, s) in [("Proje Kaynakları.7z", 12_600_000), ("Film.part1.rar", 52_428_800), ("Film.part2.rar", 31_457_280),
                       ("Sunum.key", 8_900_000), ("Fatura-Aralık.pdf", 132_000)] {
            try Data(count: s).write(to: desk.appendingPathComponent(self.n(n)))
        }
        try fm.createDirectory(at: desk.appendingPathComponent(n("Projeler")), withIntermediateDirectories: true)
        return desk
    }

    // MARK: Çizim

    private func wait(_ cond: () -> Bool) throws {
        let end = Date().addingTimeInterval(10)
        while !cond() {
            if Date() > end { throw XCTSkip("zaman aşımı") }
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    }

    /// Görünümü ekran dışı bir pencerede çizer; macOS penceresi gibi başlık çubuğu ekler.
    private func snapshot<V: View>(_ view: V, size: CGSize, title: String?) throws -> NSImage {
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height)
            .background(Color(nsColor: .windowBackgroundColor)))
        host.appearance = NSAppearance(named: .aqua)
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .aqua)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.frame = CGRect(origin: .zero, size: size)
        for _ in 0..<6 { host.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.1)) }
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { throw XCTSkip("çizilemedi") }
        host.cacheDisplay(in: host.bounds, to: rep)
        let content = NSImage(size: size); content.addRepresentation(rep)
        window.close()
        return chrome(content, title: title)
    }

    private func chrome(_ content: NSImage, title: String?) -> NSImage {
        let bar: CGFloat = title == nil ? 0 : 30
        let pad: CGFloat = 26
        let w = content.size.width, h = content.size.height + bar
        return NSImage(size: NSSize(width: w + pad * 2, height: h + pad * 2), flipped: false) { _ in
            let frame = NSRect(x: pad, y: pad, width: w, height: h)
            let path = NSBezierPath(roundedRect: frame, xRadius: 11, yRadius: 11)
            NSGraphicsContext.saveGraphicsState()
            let sh = NSShadow(); sh.shadowColor = NSColor(white: 0, alpha: 0.28); sh.shadowBlurRadius = 18; sh.shadowOffset = NSSize(width: 0, height: -6); sh.set()
            NSColor.windowBackgroundColor.setFill(); path.fill()
            NSGraphicsContext.restoreGraphicsState()
            NSGraphicsContext.saveGraphicsState(); path.addClip()
            content.draw(in: NSRect(x: pad, y: pad, width: w, height: content.size.height))
            if let title {
                NSColor(white: 0.93, alpha: 1).setFill()
                NSRect(x: pad, y: pad + content.size.height, width: w, height: bar).fill()
                for (i, c) in [NSColor(red: 1, green: 0.37, blue: 0.34, alpha: 1), NSColor(red: 1, green: 0.74, blue: 0.18, alpha: 1),
                               NSColor(red: 0.16, green: 0.78, blue: 0.25, alpha: 1)].enumerated() {
                    c.setFill()
                    NSBezierPath(ovalIn: NSRect(x: pad + 14 + CGFloat(i) * 20, y: pad + content.size.height + 9, width: 12, height: 12)).fill()
                }
                let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor(white: 0.25, alpha: 1)]
                let t = NSAttributedString(string: title, attributes: attrs)
                t.draw(at: NSPoint(x: pad + w / 2 - t.size().width / 2, y: pad + content.size.height + 7))
            }
            NSGraphicsContext.restoreGraphicsState()
            NSColor(white: 0, alpha: 0.12).setStroke(); path.lineWidth = 1; path.stroke()
            return true
        }
    }

    /// Sayfa/pencereyi, ana pencere boyutunda yumuşak bir arka planın ortasına koyar (GIF kareleri aynı boyda olsun).
    private func onWindow(_ img: NSImage, size: CGSize) -> NSImage {
        let W = size.width + 52, H = size.height + 30 + 52
        return NSImage(size: NSSize(width: W, height: H), flipped: false) { r in
            NSGradient(colors: [NSColor(red: 0.62, green: 0.48, blue: 0.95, alpha: 1), NSColor(red: 0.36, green: 0.20, blue: 0.72, alpha: 1)])!
                .draw(in: NSBezierPath(roundedRect: r.insetBy(dx: 26, dy: 26), xRadius: 11, yRadius: 11), angle: -90)
            let s = min(1, (W - 60) / img.size.width, (H - 60) / img.size.height)
            let w = img.size.width * s, h = img.size.height * s
            img.draw(in: NSRect(x: (W - w) / 2, y: (H - h) / 2, width: w, height: h))
            return true
        }
    }

    private func cgImage(_ img: NSImage, width: CGFloat) -> CGImage {
        let scale = width / img.size.width
        let px = CGSize(width: (img.size.width * scale).rounded(), height: (img.size.height * scale).rounded())
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(px.width), pixelsHigh: Int(px.height), bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.white.setFill(); NSRect(origin: .zero, size: px).fill()
        img.draw(in: NSRect(origin: .zero, size: px))
        NSGraphicsContext.restoreGraphicsState()
        return rep.cgImage!
    }

    private func save(_ img: NSImage, _ url: URL) throws {
        let rep = NSBitmapImageRep(cgImage: cgImage(img, width: img.size.width * 2))
        try rep.representation(using: .png, properties: [:])!.write(to: url)
    }

    private func writeGIF(_ frames: [NSImage], to url: URL, width: CGFloat) throws {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, frames.count, nil) else {
            throw XCTSkip("GIF oluşturulamadı")
        }
        CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for f in frames {
            CGImageDestinationAddImage(dest, cgImage(f, width: width),
                                       [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 2.2]] as CFDictionary)
        }
        XCTAssertTrue(CGImageDestinationFinalize(dest))
    }
}
