// Uygulama ikonunu kodla çizer: scripts/build-app.sh tarafından çağrılır.
// Kullanım: swift scripts/make-icon.swift <çıktı.iconset klasörü> [unpackfox|chest|files|folder|clamp|parcel|layers]
//           swift scripts/make-icon.swift --preview <çıktı.png>   (üç seçeneği yan yana)
import AppKit

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: r, green: g, blue: b, alpha: a)
}

/// Kenarları kemer hizasında içe doğru sıkışmış yuvarlak dikdörtgen.
func pinched(_ r: NSRect, radius: CGFloat, beltY: CGFloat, pinch: CGFloat, reach: CGFloat) -> NSBezierPath {
    let p = NSBezierPath()
    p.move(to: NSPoint(x: r.minX + radius, y: r.minY))
    p.line(to: NSPoint(x: r.maxX - radius, y: r.minY))
    p.curve(to: NSPoint(x: r.maxX, y: r.minY + radius), controlPoint1: NSPoint(x: r.maxX, y: r.minY), controlPoint2: NSPoint(x: r.maxX, y: r.minY))
    p.line(to: NSPoint(x: r.maxX, y: beltY - reach))
    p.curve(to: NSPoint(x: r.maxX - pinch, y: beltY), controlPoint1: NSPoint(x: r.maxX, y: beltY - reach * 0.45), controlPoint2: NSPoint(x: r.maxX - pinch, y: beltY - reach * 0.35))
    p.curve(to: NSPoint(x: r.maxX, y: beltY + reach), controlPoint1: NSPoint(x: r.maxX - pinch, y: beltY + reach * 0.35), controlPoint2: NSPoint(x: r.maxX, y: beltY + reach * 0.45))
    p.line(to: NSPoint(x: r.maxX, y: r.maxY - radius))
    p.curve(to: NSPoint(x: r.maxX - radius, y: r.maxY), controlPoint1: NSPoint(x: r.maxX, y: r.maxY), controlPoint2: NSPoint(x: r.maxX, y: r.maxY))
    p.line(to: NSPoint(x: r.minX + radius, y: r.maxY))
    p.curve(to: NSPoint(x: r.minX, y: r.maxY - radius), controlPoint1: NSPoint(x: r.minX, y: r.maxY), controlPoint2: NSPoint(x: r.minX, y: r.maxY))
    p.line(to: NSPoint(x: r.minX, y: beltY + reach))
    p.curve(to: NSPoint(x: r.minX + pinch, y: beltY), controlPoint1: NSPoint(x: r.minX, y: beltY + reach * 0.45), controlPoint2: NSPoint(x: r.minX + pinch, y: beltY + reach * 0.35))
    p.curve(to: NSPoint(x: r.minX, y: beltY - reach), controlPoint1: NSPoint(x: r.minX + pinch, y: beltY - reach * 0.35), controlPoint2: NSPoint(x: r.minX, y: beltY - reach * 0.45))
    p.line(to: NSPoint(x: r.minX, y: r.minY + radius))
    p.curve(to: NSPoint(x: r.minX + radius, y: r.minY), controlPoint1: NSPoint(x: r.minX, y: r.minY), controlPoint2: NSPoint(x: r.minX, y: r.minY))
    p.close()
    return p
}

/// Tokalı deri kemer.
func belt(from x0: CGFloat, to x1: CGFloat, y: CGFloat, height h: CGFloat, s: CGFloat) {
    let band = NSBezierPath(roundedRect: NSRect(x: x0, y: y - h / 2, width: x1 - x0, height: h), xRadius: h * 0.18, yRadius: h * 0.18)
    NSGradient(colors: [color(0.33, 0.30, 0.32), color(0.18, 0.16, 0.18)])!.draw(in: band, angle: -90)
    // dikiş
    color(1, 1, 1, 0.18).setStroke()
    let stitch = NSBezierPath()
    stitch.lineWidth = 3 * s
    stitch.setLineDash([10 * s, 8 * s], count: 2, phase: 0)
    stitch.move(to: NSPoint(x: x0 + 8 * s, y: y + h * 0.3)); stitch.line(to: NSPoint(x: x1 - 8 * s, y: y + h * 0.3))
    stitch.move(to: NSPoint(x: x0 + 8 * s, y: y - h * 0.3)); stitch.line(to: NSPoint(x: x1 - 8 * s, y: y - h * 0.3))
    stitch.stroke()
    // toka
    let bx = (x0 + x1) / 2 - h * 0.15
    let buckle = NSBezierPath(roundedRect: NSRect(x: bx - h * 0.62, y: y - h * 0.78, width: h * 1.24, height: h * 1.56),
                              xRadius: h * 0.16, yRadius: h * 0.16)
    buckle.lineWidth = h * 0.24
    color(0.86, 0.87, 0.90).setStroke()
    buckle.stroke()
    color(1, 1, 1, 0.6).setStroke()
    let shine = NSBezierPath()
    shine.lineWidth = h * 0.06
    shine.move(to: NSPoint(x: bx - h * 0.5, y: y + h * 0.7)); shine.line(to: NSPoint(x: bx + h * 0.3, y: y + h * 0.7))
    shine.stroke()
    // dil ve delikler
    color(0.78, 0.79, 0.82).setFill()
    NSBezierPath(roundedRect: NSRect(x: bx - h * 0.06, y: y - h * 0.5, width: h * 0.12, height: h), xRadius: h * 0.05, yRadius: h * 0.05).fill()
    color(0.08, 0.07, 0.08).setFill()
    for i in 1...2 {
        let hx = bx + h * 0.95 + CGFloat(i) * h * 0.55
        if hx < x1 - h * 0.3 { NSBezierPath(ovalIn: NSRect(x: hx, y: y - h * 0.09, width: h * 0.18, height: h * 0.18)).fill() }
    }
}

func background(_ rect: NSRect, s: CGFloat) {
    let bg = NSBezierPath(roundedRect: rect, xRadius: 185 * s, yRadius: 185 * s)
    NSGradient(colors: [color(0.50, 0.28, 0.82), color(0.27, 0.11, 0.58)])!.draw(in: bg, angle: -90)
}

func shadow(_ s: CGFloat) {
    let sh = NSShadow()
    sh.shadowColor = color(0, 0, 0, 0.35)
    sh.shadowOffset = NSSize(width: 0, height: -14 * s)
    sh.shadowBlurRadius = 28 * s
    sh.set()
}

/// A: UnpackFox (sandık) kemerle sıkıştırılmış.
func drawChest(_ rect: NSRect, _ s: CGFloat) {
    let body = NSRect(x: rect.minX + rect.width * 0.17, y: rect.minY + rect.height * 0.13, width: rect.width * 0.66, height: rect.height * 0.66)
    let beltY = body.minY + body.height * 0.47
    NSGraphicsContext.saveGraphicsState(); shadow(s)
    let path = pinched(body, radius: 46 * s, beltY: beltY, pinch: 34 * s, reach: 120 * s)
    NSGradient(colors: [color(1.0, 0.74, 0.32), color(0.91, 0.47, 0.14)])!.draw(in: path, angle: -90)
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.saveGraphicsState()
    path.addClip()
    // kapak çizgisi ve tahta dokusu
    color(0.62, 0.30, 0.06, 0.55).setFill()
    NSRect(x: body.minX, y: body.maxY - body.height * 0.27, width: body.width, height: 10 * s).fill()
    color(0.62, 0.30, 0.06, 0.22).setFill()
    for f in [0.17, 0.80] { NSRect(x: body.minX, y: body.minY + body.height * f, width: body.width, height: 5 * s).fill() }
    // köşe metalleri
    color(0.98, 0.88, 0.62).setFill()
    for (x, y) in [(body.minX, body.minY), (body.maxX - 70 * s, body.minY), (body.minX, body.maxY - 70 * s), (body.maxX - 70 * s, body.maxY - 70 * s)] {
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: 70 * s, height: 70 * s), xRadius: 14 * s, yRadius: 14 * s).fill()
    }
    // üst parlama
    color(1, 1, 1, 0.22).setFill()
    NSRect(x: body.minX, y: body.maxY - 22 * s, width: body.width, height: 22 * s).fill()
    NSGraphicsContext.restoreGraphicsState()
    // kilit
    color(0.98, 0.88, 0.62).setFill()
    NSBezierPath(roundedRect: NSRect(x: body.midX - 34 * s, y: body.maxY - body.height * 0.27 - 52 * s, width: 68 * s, height: 70 * s), xRadius: 14 * s, yRadius: 14 * s).fill()
    color(0.45, 0.22, 0.05).setFill()
    NSBezierPath(ovalIn: NSRect(x: body.midX - 9 * s, y: body.maxY - body.height * 0.27 - 26 * s, width: 18 * s, height: 18 * s)).fill()
    belt(from: body.minX + 18 * s, to: body.maxX - 18 * s, y: beltY, height: 74 * s, s: s)
}

/// B: Kâğıt yığını kemerle sıkıştırılmış.
func drawFiles(_ rect: NSRect, _ s: CGFloat) {
    let w = rect.width * 0.54, h = rect.height * 0.70
    let base = NSRect(x: rect.midX - w / 2, y: rect.minY + rect.height * 0.12, width: w, height: h)
    let beltY = base.minY + h * 0.46
    for (i, angle) in [(-10.0), 6.0, 0.0].enumerated() {
        NSGraphicsContext.saveGraphicsState()
        let t = NSAffineTransform()
        t.translateX(by: base.midX, yBy: base.midY); t.rotate(byDegrees: CGFloat(angle)); t.translateX(by: -base.midX, yBy: -base.midY)
        t.concat()
        shadow(s)
        let page = pinched(base, radius: 30 * s, beltY: beltY, pinch: 46 * s, reach: 150 * s)
        let tint: CGFloat = i == 2 ? 1.0 : (i == 1 ? 0.93 : 0.86)
        color(tint, tint, tint + 0.02 > 1 ? 1 : tint + 0.02).setFill()
        page.fill()
        if i == 2 {
            NSGraphicsContext.saveGraphicsState(); page.addClip()
            color(0.55, 0.45, 0.80, 0.55).setFill()
            for k in 0..<7 where k != 3 {
                let y = base.maxY - 90 * s - CGFloat(k) * 56 * s
                let len = k % 3 == 2 ? w * 0.45 : w * 0.66
                NSBezierPath(roundedRect: NSRect(x: base.minX + 70 * s, y: y, width: len, height: 18 * s), xRadius: 9 * s, yRadius: 9 * s).fill()
            }
            // kıvrık köşe
            color(0.80, 0.78, 0.86).setFill()
            let c = NSBezierPath()
            c.move(to: NSPoint(x: base.maxX - 90 * s, y: base.maxY)); c.line(to: NSPoint(x: base.maxX, y: base.maxY - 90 * s))
            c.line(to: NSPoint(x: base.maxX - 90 * s, y: base.maxY - 90 * s)); c.close(); c.fill()
            NSGraphicsContext.restoreGraphicsState()
        }
        NSGraphicsContext.restoreGraphicsState()
    }
    belt(from: base.minX - 6 * s, to: base.maxX + 6 * s, y: beltY, height: 78 * s, s: s)
}

/// C: Klasör kemerle sıkıştırılmış.
func drawFolder(_ rect: NSRect, _ s: CGFloat) {
    let body = NSRect(x: rect.minX + rect.width * 0.12, y: rect.minY + rect.height * 0.15, width: rect.width * 0.76, height: rect.height * 0.56)
    let beltY = body.minY + body.height * 0.48
    NSGraphicsContext.saveGraphicsState(); shadow(s)
    // sekme
    let tab = NSBezierPath(roundedRect: NSRect(x: body.minX, y: body.maxY - 40 * s, width: body.width * 0.4, height: 110 * s), xRadius: 30 * s, yRadius: 30 * s)
    color(0.30, 0.62, 0.95).setFill(); tab.fill()
    let back = NSBezierPath(roundedRect: NSRect(x: body.minX, y: body.minY + 40 * s, width: body.width, height: body.height + 20 * s), xRadius: 34 * s, yRadius: 34 * s)
    back.fill()
    NSGraphicsContext.restoreGraphicsState()
    // kâğıt
    color(1, 1, 1, 0.95).setFill()
    NSBezierPath(roundedRect: NSRect(x: body.minX + 40 * s, y: body.minY + 80 * s, width: body.width - 80 * s, height: body.height), xRadius: 18 * s, yRadius: 18 * s).fill()
    // ön yüz (sıkışmış)
    let front = pinched(NSRect(x: body.minX, y: body.minY, width: body.width, height: body.height * 0.86),
                        radius: 34 * s, beltY: beltY, pinch: 40 * s, reach: 130 * s)
    NSGradient(colors: [color(0.47, 0.76, 1.0), color(0.22, 0.55, 0.93)])!.draw(in: front, angle: -90)
    belt(from: body.minX + 14 * s, to: body.maxX - 14 * s, y: beltY, height: 76 * s, s: s)
}


/// D: Mengene bir kutuyu sıkıştırıyor.
func drawClamp(_ rect: NSRect, _ s: CGFloat) {
    let cx = rect.midX
    // kutu (yanlardan sıkışmış, üstte/altta hafif taşma)
    let box = NSRect(x: cx - 150 * s, y: rect.minY + rect.height * 0.16, width: 300 * s, height: rect.height * 0.48)
    NSGraphicsContext.saveGraphicsState(); shadow(s)
    let b = NSBezierPath(roundedRect: box, xRadius: 30 * s, yRadius: 30 * s)
    NSGradient(colors: [color(1.0, 0.76, 0.33), color(0.93, 0.50, 0.15)])!.draw(in: b, angle: -90)
    NSGraphicsContext.restoreGraphicsState()
    color(0.62, 0.30, 0.06, 0.35).setFill()
    NSRect(x: box.minX, y: box.midY - 5 * s, width: box.width, height: 10 * s).fill()
    color(1, 1, 1, 0.85).setFill()
    NSBezierPath(roundedRect: NSRect(x: cx - 14 * s, y: box.minY + 40 * s, width: 28 * s, height: box.height - 80 * s), xRadius: 10 * s, yRadius: 10 * s).fill()
    // çeneler
    let steel = NSGradient(colors: [color(0.88, 0.89, 0.93), color(0.58, 0.60, 0.67)])!
    for side in [-1.0, 1.0] {
        let x = side < 0 ? box.minX - 74 * s : box.maxX + 4 * s
        let jaw = NSBezierPath(roundedRect: NSRect(x: x, y: box.minY - 30 * s, width: 70 * s, height: box.height + 60 * s), xRadius: 16 * s, yRadius: 16 * s)
        NSGraphicsContext.saveGraphicsState(); shadow(s); steel.draw(in: jaw, angle: 0); NSGraphicsContext.restoreGraphicsState()
    }
    // vida mili ve kol
    let rodY = box.maxY + 70 * s
    steel.draw(in: NSBezierPath(roundedRect: NSRect(x: box.minX - 74 * s, y: rodY - 16 * s, width: box.width + 220 * s, height: 32 * s), xRadius: 16 * s, yRadius: 16 * s), angle: -90)
    for side in [-1.0, 1.0] {
        let x = side < 0 ? box.minX - 54 * s : box.maxX + 24 * s
        steel.draw(in: NSBezierPath(rect: NSRect(x: x, y: box.maxY + 20 * s, width: 30 * s, height: 50 * s)), angle: 0)
    }
    color(0.27, 0.11, 0.58).setFill()
    NSBezierPath(ovalIn: NSRect(x: box.maxX + 100 * s, y: rodY - 60 * s, width: 44 * s, height: 120 * s)).fill()
    color(0.85, 0.86, 0.90).setFill()
    NSBezierPath(ovalIn: NSRect(x: box.maxX + 106 * s, y: rodY - 52 * s, width: 32 * s, height: 104 * s)).fill()
}

/// E: Sicimle bağlanmış kraft kâğıdı paket.
func drawParcel(_ rect: NSRect, _ s: CGFloat) {
    let box = NSRect(x: rect.minX + rect.width * 0.16, y: rect.minY + rect.height * 0.16, width: rect.width * 0.68, height: rect.height * 0.56)
    NSGraphicsContext.saveGraphicsState(); shadow(s)
    let b = NSBezierPath(roundedRect: box, xRadius: 36 * s, yRadius: 36 * s)
    NSGradient(colors: [color(0.86, 0.67, 0.45), color(0.70, 0.50, 0.30)])!.draw(in: b, angle: -90)
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.saveGraphicsState(); b.addClip()
    color(1, 1, 1, 0.12).setFill()
    NSRect(x: box.minX, y: box.maxY - 30 * s, width: box.width, height: 30 * s).fill()
    // kâğıt katlama çizgileri
    color(0.45, 0.30, 0.15, 0.25).setStroke()
    let fold = NSBezierPath(); fold.lineWidth = 5 * s
    fold.move(to: NSPoint(x: box.minX, y: box.minY + 40 * s)); fold.line(to: NSPoint(x: box.minX + 90 * s, y: box.minY))
    fold.move(to: NSPoint(x: box.maxX, y: box.minY + 40 * s)); fold.line(to: NSPoint(x: box.maxX - 90 * s, y: box.minY))
    fold.stroke()
    NSGraphicsContext.restoreGraphicsState()
    // sicim (çapraz)
    let twine = color(0.55, 0.32, 0.88)
    twine.setFill()
    NSRect(x: box.midX - 16 * s, y: box.minY, width: 32 * s, height: box.height).fill()
    NSRect(x: box.minX, y: box.midY - 16 * s, width: box.width, height: 32 * s).fill()
    // fiyonk
    for side in [-1.0, 1.0] {
        let loop = NSBezierPath()
        let o = NSPoint(x: box.midX, y: box.maxY + 4 * s)
        loop.move(to: o)
        loop.curve(to: o, controlPoint1: NSPoint(x: o.x + CGFloat(side) * 190 * s, y: o.y + 150 * s), controlPoint2: NSPoint(x: o.x + CGFloat(side) * 200 * s, y: o.y - 20 * s))
        loop.lineWidth = 30 * s
        twine.setStroke(); loop.stroke()
    }
    NSBezierPath(ovalIn: NSRect(x: box.midX - 34 * s, y: box.maxY - 30 * s, width: 68 * s, height: 68 * s)).fill()
    // etiket
    color(0.98, 0.96, 0.90).setFill()
    let tag = NSBezierPath(roundedRect: NSRect(x: box.minX + 50 * s, y: box.minY + 50 * s, width: 170 * s, height: 100 * s), xRadius: 14 * s, yRadius: 14 * s)
    tag.fill()
    color(0.55, 0.32, 0.88, 0.6).setFill()
    for k in 0..<2 { NSBezierPath(roundedRect: NSRect(x: box.minX + 74 * s, y: box.minY + 112 * s - CGFloat(k) * 34 * s, width: k == 0 ? 120 * s : 80 * s, height: 14 * s), xRadius: 7 * s, yRadius: 7 * s).fill() }
}

/// F: Sade, modern: akordeon gibi sıkışmış katmanlar ve ok.
func drawLayers(_ rect: NSRect, _ s: CGFloat) {
    let cx = rect.midX
    let colors = [color(1.0, 0.82, 0.40), color(1.0, 0.66, 0.30), color(0.98, 0.50, 0.26), color(0.94, 0.36, 0.30)]
    for (i, c) in colors.enumerated() {
        let y = rect.minY + rect.height * 0.16 + CGFloat(i) * 62 * s
        let w = 520 * s - CGFloat(i) * 0 * s
        let layer = NSBezierPath(roundedRect: NSRect(x: cx - w / 2, y: y, width: w, height: 54 * s), xRadius: 27 * s, yRadius: 27 * s)
        NSGraphicsContext.saveGraphicsState(); shadow(s); c.setFill(); layer.fill(); NSGraphicsContext.restoreGraphicsState()
    }
    // aşağı bakan iki ok (sıkıştırma)
    color(1, 1, 1, 0.95).setFill()
    let top = rect.minY + rect.height * 0.16 + 4 * 62 * s + 40 * s
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: cx - 34 * s, y: top + 170 * s))
    arrow.line(to: NSPoint(x: cx + 34 * s, y: top + 170 * s))
    arrow.line(to: NSPoint(x: cx + 34 * s, y: top + 80 * s))
    arrow.line(to: NSPoint(x: cx + 90 * s, y: top + 80 * s))
    arrow.line(to: NSPoint(x: cx, y: top))
    arrow.line(to: NSPoint(x: cx - 90 * s, y: top + 80 * s))
    arrow.line(to: NSPoint(x: cx - 34 * s, y: top + 80 * s))
    arrow.close()
    arrow.fill()
}

/// UnpackFox: dosya sekmeleri ve iki yandan sıkışan arşiv kutusu.
func drawUnpackFox(_ rect: NSRect, _ s: CGFloat) {
    let cx = rect.midX
    func panel(_ width: CGFloat, _ y: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> NSBezierPath {
        let bounds = NSRect(x: cx - width * s / 2, y: y * s, width: width * s, height: height * s)
        return NSBezierPath(roundedRect: bounds, xRadius: radius * s, yRadius: radius * s)
    }

    NSGraphicsContext.saveGraphicsState()
    shadow(s)
    color(0.18, 0.12, 0.37).setFill()
    panel(554, 485, 238, 51).fill()
    NSGraphicsContext.restoreGraphicsState()

    color(0.74, 0.67, 0.95).setFill()
    panel(435, 580, 211, 30).fill()
    NSColor.white.setFill()
    panel(492, 532, 210, 28).fill()
    color(0.72, 0.66, 0.87).setFill()
    panel(312, 677, 17, 8).fill()

    let box = NSRect(x: cx - 290 * s, y: 243 * s, width: 580 * s, height: 385 * s)
    let waist = 445 * s
    let face = pinched(box, radius: 52 * s, beltY: waist, pinch: 39 * s, reach: 145 * s)
    NSGraphicsContext.saveGraphicsState()
    shadow(s)
    NSColor.white.setFill()
    face.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [color(1, 0.99, 0.97), color(0.82, 0.81, 0.94)])!.draw(in: face, angle: -90)
    belt(from: box.minX + 25 * s, to: box.maxX - 25 * s, y: waist, height: 68 * s, s: s)
}

/// Sade kayış (dikişsiz, düz renk) ve gümüş toka.
func simpleStrap(x0: CGFloat, x1: CGFloat, y: CGFloat, h: CGFloat, fill: NSColor) {
    let band = NSBezierPath(roundedRect: NSRect(x: x0, y: y - h / 2, width: x1 - x0, height: h), xRadius: h * 0.22, yRadius: h * 0.22)
    fill.setFill(); band.fill()
    let bw = h * 1.15, bh = h * 1.45
    let buckle = NSBezierPath(roundedRect: NSRect(x: (x0 + x1) / 2 - bw / 2, y: y - bh / 2, width: bw, height: bh), xRadius: h * 0.22, yRadius: h * 0.22)
    buckle.lineWidth = h * 0.2
    NSColor.white.setStroke(); buckle.stroke()
}

/// G: Sade beyaz kutu ve mor kayış (macOS sistem ikonları tarzı).
func drawSimpleBox(_ rect: NSRect, _ s: CGFloat) {
    let box = NSRect(x: rect.midX - 250 * s, y: rect.minY + 150 * s, width: 500 * s, height: 430 * s)
    NSGraphicsContext.saveGraphicsState(); shadow(s)
    let b = NSBezierPath(roundedRect: box, xRadius: 70 * s, yRadius: 70 * s)
    NSGradient(colors: [color(1, 1, 1), color(0.90, 0.90, 0.94)])!.draw(in: b, angle: -90)
    NSGraphicsContext.restoreGraphicsState()
    // kapak çizgisi
    color(0.80, 0.78, 0.88).setFill()
    NSRect(x: box.minX, y: box.maxY - 130 * s, width: box.width, height: 8 * s).fill()
    // dikey kayış
    let strap = color(0.52, 0.30, 0.86)
    strap.setFill()
    NSBezierPath(rect: NSRect(x: box.midX - 40 * s, y: box.minY, width: 80 * s, height: box.height)).fill()
    let bw: CGFloat = 120 * s, bh: CGFloat = 100 * s
    let buckle = NSBezierPath(roundedRect: NSRect(x: box.midX - bw / 2, y: box.maxY - 130 * s - bh / 2 + 4 * s, width: bw, height: bh), xRadius: 22 * s, yRadius: 22 * s)
    buckle.lineWidth = 18 * s
    color(0.93, 0.93, 0.96).setStroke(); buckle.stroke()
}

/// H: Kayışla bağlanmış üç yumuşak katman (arşiv yığını), pastel tonlar.
func drawBoundStack(_ rect: NSRect, _ s: CGFloat) {
    let w: CGFloat = 520 * s, h: CGFloat = 130 * s, gap: CGFloat = 20 * s
    let tones = [color(0.99, 0.80, 0.42), color(0.55, 0.78, 1.0), color(0.98, 0.98, 1.0)]
    let baseY = rect.minY + 170 * s
    for (i, c) in tones.enumerated() {
        let r = NSRect(x: rect.midX - w / 2, y: baseY + CGFloat(i) * (h + gap), width: w, height: h)
        NSGraphicsContext.saveGraphicsState(); shadow(s)
        c.setFill(); NSBezierPath(roundedRect: r, xRadius: 40 * s, yRadius: 40 * s).fill()
        NSGraphicsContext.restoreGraphicsState()
        color(0, 0, 0, 0.06).setFill()
        NSBezierPath(roundedRect: NSRect(x: r.minX, y: r.minY, width: r.width, height: 18 * s), xRadius: 9 * s, yRadius: 9 * s).fill()
    }
    // dikey kayış
    let top = baseY + 3 * h + 2 * gap
    color(0.20, 0.12, 0.38).setFill()
    NSBezierPath(roundedRect: NSRect(x: rect.midX - 42 * s, y: baseY - 24 * s, width: 84 * s, height: top - baseY + 48 * s), xRadius: 18 * s, yRadius: 18 * s).fill()
    let bw: CGFloat = 130 * s, bh: CGFloat = 112 * s
    let buckle = NSBezierPath(roundedRect: NSRect(x: rect.midX - bw / 2, y: baseY + 1.5 * h + gap - bh / 2, width: bw, height: bh), xRadius: 24 * s, yRadius: 24 * s)
    buckle.lineWidth = 20 * s
    color(0.94, 0.94, 0.97).setStroke(); buckle.stroke()
}

func drawIcon(_ variant: String, size: CGFloat) -> NSImage {
    NSImage(size: NSSize(width: size, height: size), flipped: false) { r in
        let s = size / 1024
        let rect = r.insetBy(dx: 100 * s, dy: 100 * s)
        background(rect, s: s)
        switch variant {
        case "unpackfox": drawUnpackFox(rect, s)
        case "files": drawFiles(rect, s)
        case "folder": drawFolder(rect, s)
        case "clamp": drawClamp(rect, s)
        case "parcel": drawParcel(rect, s)
        case "layers": drawLayers(rect, s)
        case "simplebox": drawSimpleBox(rect, s)
        case "stack": drawBoundStack(rect, s)
        default: drawChest(rect, s)
        }
        return true
    }
}

func png(_ img: NSImage, _ w: Int, _ h: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    img.draw(in: NSRect(x: 0, y: 0, width: w, height: h))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let args = CommandLine.arguments
if args.count > 2, args[1] == "--preview" {
    let all = ["chest": "A", "files": "B", "folder": "C", "clamp": "D", "parcel": "E", "layers": "F", "simplebox": "G", "stack": "H"]
    let names = args.count > 3 ? Array(args[3...]) : ["chest", "files", "folder"]
    let variants = names.map { ($0, all[$0] ?? $0) }
    let n = CGFloat(variants.count)
    let tile: CGFloat = 512
    let sheet = NSImage(size: NSSize(width: tile * n, height: tile + 70), flipped: false) { _ in
        NSColor(white: 0.96, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: tile * n, height: tile + 70).fill()
        for (i, v) in variants.enumerated() {
            drawIcon(v.0, size: tile).draw(in: NSRect(x: CGFloat(i) * tile, y: 70, width: tile, height: tile))
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.boldSystemFont(ofSize: 44), .foregroundColor: NSColor.black]
            let str = NSAttributedString(string: v.1, attributes: attrs)
            str.draw(at: NSPoint(x: CGFloat(i) * tile + tile / 2 - str.size().width / 2, y: 14))
        }
        return true
    }
    try! png(sheet, Int(tile * n), Int(tile + 70)).write(to: URL(fileURLWithPath: args[2]))
    exit(0)
}

let out = URL(fileURLWithPath: args[1])
let variant = args.count > 2 ? args[2] : "unpackfox"
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = base * scale
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try! png(drawIcon(variant, size: CGFloat(px)), px, px).write(to: out.appendingPathComponent(name))
    }
}
