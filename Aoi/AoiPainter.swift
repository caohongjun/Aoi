import CoreGraphics

/// A cropped cel in the original scene coordinates. Bake soft matte edges once,
/// so only a rigid translation or rotation is needed during playback.
private struct Cel {
    let pixels: CGImage
    let bounds: CGRect

    init?(_ source: CGImage, outline: CGPath, feather: Int) {
        bounds = outline.boundingBoxOfPath.insetBy(dx: -CGFloat(feather), dy: -CGFloat(feather)).integral
        guard let ctx = CGContext(data: nil, width: Int(bounds.width), height: Int(bounds.height),
                                  bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.translateBy(x: -bounds.minX, y: bounds.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.setBlendMode(.copy)
        ctx.setLineJoin(.round)
        for i in stride(from: feather, through: 1, by: -1) {
            ctx.addPath(outline)
            ctx.setLineWidth(2 * CGFloat(i))
            ctx.setStrokeColor(gray: 1, alpha: AoiMotion.ease(1 - Double(i) / Double(feather + 1)))
            ctx.strokePath()
        }
        ctx.addPath(outline)
        ctx.fillPath()
        ctx.setBlendMode(.sourceIn)
        ctx.translateBy(x: 0, y: 1804)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(source, in: CGRect(x: 0, y: 0, width: 872, height: 1804))
        guard let image = ctx.makeImage() else { return nil }
        pixels = image
    }

    func draw(_ c: CGContext) {
        c.saveGState()
        c.translateBy(x: bounds.minX, y: bounds.maxY)
        c.scaleBy(x: 1, y: -1)
        c.draw(pixels, in: CGRect(origin: .zero, size: bounds.size))
        c.restoreGState()
    }
}

/// Both the phone canvas and the offline movie use these exact assets.
struct AoiArtwork {
    fileprivate let idle, turn, drawing, blink, desk, fabric, hand: Cel
    let base: CGImage

    init?(teal: Bool, load: (String) -> CGImage?) {
        let prefix = teal ? "Teal" : "Aoi"
        func polygon(_ points: [(CGFloat, CGFloat)]) -> CGPath {
            let path = CGMutablePath()
            path.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
            path.closeSubpath()
            return path
        }
        // Keep the neck, hair, collar and shoulders on the same cel.
        let upper = polygon([(231, 535), (292, 321), (418, 245), (570, 240), (674, 340),
                             (736, 565), (753, 708), (706, 840), (641, 863), (546, 867),
                             (447, 782), (339, 713), (244, 628)])
        let eyes = CGMutablePath()
        let transform = CGAffineTransform(translationX: 460, y: 501).rotated(by: -0.39)
        eyes.addRoundedRect(in: CGRect(x: -95, y: -29, width: 190, height: 58),
                            cornerWidth: 26, cornerHeight: 26, transform: transform)

        // Backing plates only cover the narrow area revealed by the moving hand.
        let paper = polygon([(117, 878), (164, 838), (199, 842), (229, 771), (243, 773),
                             (238, 803), (208, 854), (194, 904), (teal ? 232 : 259, 915), (teal ? 229 : 257, 922), (198, 937), (179, 955),
                             (172, 974), (167, 974), (165, 949), (131, 934), (118, 918)])
        var offset = CGAffineTransform(translationX: 19, y: 4)
        let sleeve = polygon([(202, 849), (217, 825), (228, 819), (224, 840), (208, 865)])
        let hand = CGMutablePath()
        hand.move(to: CGPoint(x: 204, y: 849))
        hand.addLine(to: CGPoint(x: 231, y: 775))
        hand.addCurve(to: CGPoint(x: 245, y: 780), control1: CGPoint(x: 234, y: 768), control2: CGPoint(x: 247, y: 771))
        hand.addLine(to: CGPoint(x: 217, y: 854))
        hand.addQuadCurve(to: CGPoint(x: 270, y: 849), control: CGPoint(x: 246, y: 851))
        let edge: CGFloat = teal ? 296 : 306
        hand.addQuadCurve(to: CGPoint(x: edge, y: 925), control: CGPoint(x: edge + 9, y: 864))
        hand.addLine(to: CGPoint(x: 207, y: 926))
        hand.addLine(to: CGPoint(x: 197, y: 930))
        hand.addQuadCurve(to: CGPoint(x: 185, y: 947), control: CGPoint(x: 211, y: 954))
        hand.addLine(to: CGPoint(x: 169, y: 974))
        hand.addLine(to: CGPoint(x: 171, y: 947))
        hand.addCurve(to: CGPoint(x: 123, y: 923), control1: CGPoint(x: 151, y: 945), control2: CGPoint(x: 123, y: 938))
        hand.addCurve(to: CGPoint(x: 128, y: 880), control1: CGPoint(x: 110, y: 911), control2: CGPoint(x: 118, y: 894))
        hand.addCurve(to: CGPoint(x: 151, y: 845), control1: CGPoint(x: 128, y: 860), control2: CGPoint(x: 144, y: 864))
        hand.addQuadCurve(to: CGPoint(x: 177, y: 838), control: CGPoint(x: 158, y: 833))
        hand.closeSubpath()
        guard let base = load(prefix + "Drawing"),
              let up = load(prefix + "Idle"), let mid = load(prefix + "Turn"),
              let closed = load("AoiBlink"), let room = load("EmptyStudio"),
              let drawing = Cel(base, outline: upper, feather: 30),
              let idle = Cel(up, outline: upper, feather: 30),
              let turn = Cel(mid, outline: upper, feather: 30),
              let blink = Cel(closed, outline: eyes, feather: 8),
              let desk = Cel(room, outline: paper, feather: 16),
              let backing = sleeve.copy(using: &offset),
              let fabric = Cel(base, outline: backing, feather: 6),
              let grip = Cel(base, outline: hand, feather: 1)
        else { return nil }
        self.hand = grip
        self.base = base
        self.idle = idle
        self.turn = turn
        self.drawing = drawing
        self.blink = blink
        self.desk = desk
        self.fabric = fabric
    }
}

struct AoiPainter {
    let c: CGContext
    let m: AoiMotion
    let art: AoiArtwork

    func draw() {
        c.saveGState()
        c.translateBy(x: 0, y: 1804)
        c.scaleBy(x: 1, y: -1)
        c.draw(art.base, in: CGRect(x: 0, y: 0, width: 872, height: 1804))
        c.restoreGState()
        c.saveGState()
        c.translateBy(x: 0, y: -2 * m.breath)
        switch m.pose {
        case .drawing: art.drawing.draw(c)
        case .turn: art.turn.draw(c)
        case .idle: art.idle.draw(c)
        case .blink:
            art.idle.draw(c)
            art.blink.draw(c)
        }
        c.restoreGState()
        art.desk.draw(c)
        c.saveGState()
        c.translateBy(x: -19, y: -4)
        art.fabric.draw(c)
        c.restoreGState()
        drawHand()
    }

    private func drawHand() {
        if m.inkOpacity > 0 {
            c.setStrokeColor(red: 0.23, green: 0.16, blue: 0.24, alpha: 0.42 * m.inkOpacity)
            c.setLineWidth(0.85)
            c.setLineCap(.round)
            c.move(to: AoiMotion.ink(0))
            for i in 0...Int(360 * m.stroke) { c.addLine(to: AoiMotion.ink(Double(i) / 360)) }
            c.addLine(to: AoiMotion.ink(m.stroke))
            c.strokePath()
        }

        c.saveGState()
        c.concatenate(m.handTransform)
        c.setFillColor(red: 0.22, green: 0.10, blue: 0.18, alpha: 0.12)
        c.fillEllipse(in: CGRect(x: 148, y: 915, width: 107, height: 38))
        art.hand.draw(c)
        c.restoreGState()
    }
}
