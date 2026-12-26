import CoreGraphics
import Foundation

/// Art coordinates use the 872 x 1804 studio, y down. Curves are drawn in joint-local space.
struct AoiPainter {
    let c: CGContext
    let m: AoiMotion
    let teal: Bool

    private let outline = 0x502f3b
    private let ink = 0x251934
    private let glow = 0xffd28a
    private let pink = 0xce7263
    private var cloth: [Int] { teal ? [0x60918a,0x285468,0x132d48] : [0xffebbd,0xe5bd9d,0x986969] }
    private var fold: Int { teal ? 0x102940 : 0x804f53 }
    private var seam: Int { teal ? 0x7cabb1 : 0xffedc5 }
    private var hair: [Int] { [0x9a5953,0x44334e,0x201c35,0x322541] }
    private var skin: [Int] { [0xffdfa6,0xffbd92,0xe3836f] }
    private func color(_ rgb: Int, _ alpha: Double = 1) -> CGColor {
        CGColor(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255,
                blue: Double(rgb & 255)/255, alpha: alpha)
    }
    private func layer(_ x: Double, _ y: Double, _ radians: Double = 0, _ draw: () -> Void) {
        c.saveGState()
        c.translateBy(x: x,y: y)
        c.rotate(by: radians)
        draw()
        c.restoreGState()
    }
    private func ellipse(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ fill: Int, _ alpha: Double = 1) {
        c.setFillColor(color(fill,alpha))
        c.fillEllipse(in: CGRect(x:x-rx,y:y-ry,width:2*rx,height:2*ry))
    }
    // An initial point followed by cubic Bézier segments.
    private func path(_ v: [Double]) -> CGMutablePath {
        precondition(v.count % 6 == 2)
        let p = CGMutablePath()
        p.move(to: CGPoint(x:v[0],y:v[1]))
        for j in stride(from: 2,to:v.count,by:6) {
            p.addCurve(to: CGPoint(x:v[j+4],y:v[j+5]),control1: CGPoint(x:v[j],y:v[j+1]),
                       control2: CGPoint(x:v[j+2],y:v[j+3]))
        }
        return p
    }
    private func line(_ v: [Double], _ rgb: Int, _ width: Double = 1.4, _ opacity: Double = 1) {
        c.addPath(path(v)); c.setStrokeColor(color(rgb,opacity)); c.setLineWidth(width); c.strokePath()
    }
    private func fill(_ v: [Double], _ rgb: Int, _ opacity: Double = 1) {
        c.addPath(path(v)); c.setFillColor(color(rgb,opacity)); c.fillPath()
    }
    private func shade(_ v: [Double], _ hues: [Int], _ edge: Int? = nil, _ tilt: Double = 0.38) {
        let p = path(v)
        let box = p.boundingBoxOfPath
        let ramp = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                              colors: hues.map { color($0) } as CFArray, locations: nil)!
        c.saveGState()
        c.addPath(p); c.clip()
        c.drawLinearGradient(ramp, start: CGPoint(x:box.minX,y:box.minY),
                            end: CGPoint(x:box.maxX,y:box.minY+box.height*tilt),
                            options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        c.restoreGState()
        if let edge { line(v,edge,1.85) }
    }

    func draw() {
        c.saveGState()
        c.setLineJoin(.round); c.setLineCap(.round)
        let b = 5 * m.breath - 9 * m.nod
        let lean = -16 * m.nod + 1.6 * m.breath
        layer(0,0) {
            c.setShadow(offset: .zero, blur: 16, color: color(0x532235,0.6))
            ellipse(499,937,327,34,0x692132,0.36)
        }
        if m.stroke > 0 && m.inkOpacity > 0 {
            c.beginPath()
            c.move(to: AoiMotion.ink(0))
            for i in 1...max(1,Int(480*m.stroke)) { c.addLine(to:AoiMotion.ink(Double(i)/480)) }
            c.setLineWidth(1.1); c.setStrokeColor(color(0x534354,0.46*m.inkOpacity)); c.strokePath()
        }
        body(b, lean)
        drawingArm(b)
        restingArm(b,lean)
        head(b,lean)
        c.restoreGState()
    }

    private func body(_ b: Double, _ lean: Double) {
        layer(lean, -b) {
            shade([282,914+b, 304,817  ,304,693,358,635, 391,606,450,615,457,553,
                   487,545,558,527,586,536, 580,619,684,577,738,665,
                   797,756,753,848,735,942+b, 609,936+b,426,926+b,282,914+b],cloth,outline)
            shade([441,575, 458,625,422,627,407,646, 448,711,496,734,557,686,
                   575,665,611,628,615,608, 573,598,587,551,574,510,
                   534,488,451,526,441,575], [0xad5157,0xfba781,0xfcba87],outline)
            fill([430,591, 450,637,480,662,502,680, 510,625,567,616,575,533,
                  524,508,446,568,430,591],0x903a46,0.48)
            if !teal {
                shade([401,631, 420,660,465,700,486,714, 527,699,570,644,603,597,
                       635,702,592,848,566,928+b, 504,925+b,449,921+b,405,919+b,
                       389,810,378,706,401,631],[0xd0b9b4,0x787698,0x4a405f],outline)
                shade([409,604, 416,643,445,683,486,714, 453,709,436,723,414,755,
                       405,720,391,649,409,604],[0xffe5bd,0x9590a1],outline)
                shade([486,714, 544,683,575,627,593,588, 628,627,551,730,542,755,
                       529,737,512,713,486,714],[0xc2afaf,0x746b88],outline)
                for side in [-1.0,1.0] {
                    layer(486,717) {
                        c.scaleBy(x: side,y: 1)
                        shade([0,0, 75,-33,80,-25,61,15, 58,27,41,15,6,4,
                               25,52,39,82,31,122, 5,112,4,32,0,0],
                              [0x51496a,0x201f40],ink)
                        line([3,0,22,-10,44,-14,55,-14],0xab8190,1.4)
                    }
                }
                ellipse(486,716,12,11,0x2a233d)
                for i in 0..<3 {
                    ellipse(482,774+Double(i)*53,5,6,0xffd59a)
                }
                for (x,side) in [(413.0,-1.0),(600.0,1.0)] {
                    layer(x,620) {
                        c.scaleBy(x:side,y:1)
                        shade([0,-23, -6,55,-19,196,-40,306+b,
                               -8,303+b,3,307+b,9,302+b, 30,188,38,50,33,-9,
                               19,-18,12,-25,0,-23],cloth,outline)
                        for i in 0..<41 {
                            let y = Double(i)*7
                            let x = -0.09*y - 0.00012*y*y
                            line([x,y,x+14,y+5,x+39,y+6,x+46,y+4],fold,1.4,0.4)
                        }
                    }
                }
            } else {
                line([404,631,452,746,569,725,620,604],fold,23)
                line([404,631,452,746,569,725,620,604],seam,2)
                flower(548,793,0.8)
            }
            fill([322,906, 337,870,326,739,358,685, 349,790,405,831,391,914],fold,0.26)
            fill([590,909, 603,867,663,735,697,722, 682,781,633,879,672,925],fold,0.42)
        }
    }

    private func restingArm(_ b: Double, _ lean: Double) {
        shade([543,925, 515,913,481,885,448,909, 420,917,382,942,373,966,
               368,980,382,977,397,967, 402,978,411,972,424,965,
               432,975,448,970,455,968, 458,976,468,974,476,969,
               492,967,511,980,549,969,
               557,957,550,940,543,925],skin,outline)
        line([397,967, 414,945,421,941,447,929],pink,1.8)
        line([424,965,440,949,445,950,460,941],pink,1.8)
        line([455,968,463,960,469,955,475,953],pink,1.4)
        line([420,939,431,924,450,918,471,910],0xffe7b2,3)
        line([381,957,399,933,437,917,454,910],glow,4)
        shade([635+lean,629-b, 694+lean,592-b,749,671,773,741,
               790,788,829,838,824,877, 844,920,835,967,805,980,
               753,1006,601,976,538,985, 521,947,524,900,537,885,
               564,878,580,879,604,870, 629,858,646,850,674,854,
               661,814,619,701,635+lean,629-b], cloth,outline,0.85)
        fill([579,967, 625,941,699,962,722,923, 698,963,764,940,806,923,
              770,982,636,977,579,967],fold,0.28)
        fill([692,845, 746,834,787,839,799,865, 761,848,724,858,692,845],fold,0.33)
        for i in 0..<6 {
            let x = 599 + Double(i)*29
            line([x,876,x+33,895,x+39,925,x+33,950],fold,2,0.38)
            line([x-3,876,x+30,895,x+36,925,x+30,950],seam,3,0.45)
        }
        cuff(534,892,0.08)
    }

    private func cuff(_ x: Double, _ y: Double, _ a: Double) {
        layer(x,y,a) {
            shade([-6,1, 1,-6,39,-4,51,1, 62,31,62,62,50,88,
                   40,94,16,90,-3,88, 3,61,-4,25,-6,1],cloth,outline,1)
            for i in 0..<12 {
                let y = Double(i)*7+3
                line([0,y, 15,y+2,28,y-3,51,y],fold,1.6,0.55)
                line([0,y+2,15,y+4,28,y-1,51,y+2],seam,1.1,0.72)
            }
        }
    }

    private func drawingArm(_ b: Double) {
        let p = m.tip
        let x = p.x + 64, y = p.y - 112
        shade([393,611-b, 331,619-b,314,705,283,748, 260,788,245,761,x-11, y,
               x-26,y+52,x-10,y+86,x+36,y+89, 342,941,347,885,365,857,
               384,795,403,673,393,611-b], cloth,outline,0.78)
        line([389,612-b,336,626-b,316,707,283,747],glow,5)
        fill([282,769,322,737,342,724,368,716,312,745,308,778,282,769],fold,0.36)
        line([285,804,318,782,341,786,348,807],fold,3,0.48)
        line([281,809,312,787,341,791,345,810],seam,4,0.76)
        shade([x,y, x+15,y-42,314,796,339,824, 369,842,348,887,338,906,
               321,926,x+18,y+95,x,y+87, x-10,y+60,x-11,y+28,x,y],cloth,outline)
        cuff(x-8,y-3,0.03)
        ellipse(p.x+17,972,48,6,0x663040,0.18)
        layer(p.x,p.y,0.04*sin(m.time * .pi * 1.5)-0.055*m.lift) {
            // Palm behind the barrel, thumb and index wrapped over it.
            shade([61,-111, 27,-125,15,-125,-4,-112, -17,-107,-31,-83,-33,-62,
                   -32,-39,-13,-23,7,-23, 35,-25,52,-37,72,-34,
                   76,-59,71,-91,61,-111],skin,outline)
            for i in 0..<3 {
                let x = -23+Double(i)*10
                let y = -39-Double(i)*10
                shade([x-10,y-26,x-24,y-19,x-6,y-3,x+6,y+5,
                       x+24,y+9,x+27,y-2,x+10,y-13,
                       x+3,y-20,x,y-33,x-10,y-26],skin,outline)
            }
            layer(0,0,0.35+0.05*cos(4 * .pi * m.stroke)) {
                shade([0,0,-1,-3,-4,-11,-6,-23, -6,-68,-6,-115,-6,-189,
                       -1,-194,5,-191,6,-188, 6,-155,6,-71,6,-23,
                       5,-15,2,-4,0,0],[0x44355c,0x201c39],ink)
                line([-3,-23,-3,-70,-3,-138,-3,-184],0x9f92ae,2)
                line([-5,-183,-3,-185,3,-185,5,-183],glow,5)
                fill([-5,-23, -2,-25,2,-25,5,-23,3,-16,1,-9,0,-6,-2,-12,-4,-18,-5,-23],glow)
            }
            shade([51,-84, 35,-71,24,-72,12,-55, 4,-40,17,-37,28,-41,
                   37,-44,44,-52,51,-57],skin,outline)
            shade([-19,-100, -8,-130,8,-127,15,-111, 22,-101,24,-79,25,-69,
                   27,-54,14,-49,7,-62, -4,-83,-8,-83,-16,-87],skin,outline)
            line([10,-72,15,-73,19,-71,19,-64],pink,1.3)
            line([-19,-100,-7,-128,6,-125,11,-115],0xffe7aa,4)
        }
    }

    private func head(_ b: Double, _ lean: Double) {
        let n = m.nod
        let s = m.sway
        let x = 474 + lean - 24*n
        let y = 453 - b + 43*n
        let tilt = -0.17 + 0.56*n + m.breath*0.012
        let tx = x + 151*cos(tilt) - 101*sin(tilt)
        let ty = y + 151*sin(tilt) + 101*cos(tilt)
        // Gravity keeps the ponytail below its tie as the chin rotates.
        layer(tx,ty,0.002*s) {
            let l = 280 - 62*n
            shade([-15,1, 12,98, -32,119, 30+s,l-40,
                   39+s,l-13,6+s,l,0,l-8, 97+s,l,123,166,81,102,
                   47,47,77,4,8,-16, -1,-20,-12,-14,-15,1],hair,ink)
            for i in 0..<10 {
                let k = Double(i)
                line([1+k*3,6, 72+k*3,114, -21+k*12+s,158,36+s+k*2,l-24],
                     i%2 == 0 ? 0xa36a72 : ink,1.4,0.44)
            }
            line([21,0,116,97,91+s,254,-17+s,l+5],ink,2)
            line([7,6,7,137,58+s,l-47,71+s,l-9],0xbc7770,1.4)
            for j in 0...6 {
                let k = Double(j)
                ellipse(k*6-14,22-k*5,10,13,0x62445a)
                ellipse(k*6-15,19-k*5,8,10,0xe2b19f)
            }
        }
        layer(x,y,tilt) {
            shade([-157,95,-207,-32,-164,-188,-22,-196,
                   100,-216,193,-120,183,10, 183,94,136,170,80,162,
                   0,173,-124,168,-157,95],hair,ink)
            line([-170,39,-203,-117,-103,-218,14,-195],glow,5)
            let turn = -30*n
            // The jaw, ear, eyes and fringe turn by different amounts.
            let contour: [Double] = [-131,10, -132,69,-105+turn,108,-66+turn,139,
                                     -44+turn,154,-19+turn,175,-3+turn,171,
                                     17+turn,169,81+turn,134,101,97,
                                     153,42,139,-88,69,-121,
                                     -44,-167,-141,-117,-131,10]
            shade(contour,[0xffd491,0xffc39d,0xf19784],outline,0.65)
            c.saveGState()
            c.addPath(path(contour)); c.clip()
            fill([-143,-96, -82,-124,85,-152,110,-52, 97,0,59,1,44,-17,
                  59,3,14,13,9,-16, -6,16,-51,-16,-62,-28,
                  -67,6,-119,28,-154,0],0xb95350,0.36)
            for side in [-1.0,1.0] {
                let cheek = -12+turn + side*77
                for j in 1...14 {
                    ellipse(cheek,72+16*n,Double(j)*3.6,Double(j)*1.95,0xeb6b64,0.03)
                }
                for j in -3...3 {
                    let xx = cheek+6*Double(j)
                    line([xx,70+16*n,xx-2,74+16*n,xx-4,77+16*n,xx-5,79+16*n],0xc96261,1.05,0.5)
                }
            }
            c.restoreGState()
            layer(114 - 9*n,52) {
                shade([-14,-19, 7,-48,31,-25,20,0, 12,19,1,36,-10,28],skin,outline)
                line([-3,-8,9,-30,18,-15,9,-2,3,2,7,11,-3,13],pink,2.2)
                ellipse(0,24,4,5,glow)
            }

            let fx = -12+turn, fy = 28+25*n
            eye(fx-55+9*n,fy+1, -1,1-0.23*n)
            eye(fx+57,fy,1,1.04)
            layer(fx-10*n,fy+51) {
                fill([-3,-13,-3,-5,-8,0,-1,4,2,4,4,1,-3,-13],0xd37363)
                line([-7,-6,-6,-9,-5,-11,-4,-13],0xfff1c0,3)
                let sm = 1-n
                line([-22-sm*5,39-sm*6,-9,42+sm*2,9,42+sm*2,18+sm*11,36-sm*5],0x753241,2.5)
                line([-6,48,0,50,6,49,9,47],0xffdbbd,2.7)
            }
            fringe(turn,s)
        }
    }

    private func eye(_ x: Double, _ y: Double, _ side: Double, _ width: Double) {
        let down = m.gaze
        let o = m.openness * (1-0.57*down)
        layer(x,y) {
            c.scaleBy(x:width*side,y:1)
            line([-27,-38, -5,-52,16,-54,39,-47],0x593343,3.5)
            let lid: [Double] = [-34,5, -26,15-43*o,15,15-46*o,34,-3]
            line([-32,-3, -19,2-39*o,16,5-42*o,31,-10],0xa34c56,1.3,0.72)
            if o > 0.04 {
                let white = lid + [27,9+12*o,-15,14+13*o,-34,5]
                fill(white,0xffeedb)
                c.saveGState(); c.addPath(path(white)); c.clip()
                let px = (-2-4*down)*side, py = 1 + 20*down
                ellipse(px,py,19.5,23,0x291e35)
                ellipse(px,py+2,17.3,19.6,0x4a445c)
                ellipse(px,py+6,15.4,14.7,0x7d7879)
                ellipse(px,py+10,13.2,10.4,0xe1a86c)
                ellipse(px,py-2,7.6,14,0x221934)
                line(lid,0x3a223b,19,0.34)
                ellipse(px-8*side,py-8-3*down,5-down,5-down,0xfff7d6)
                ellipse(px+10*side,py+6,2.3,2.3,0xffebc2)
                c.restoreGState()
                line([15,14+4*o,24,12+4*o,27,10,29,7],0x7e4553,1.3)
            }
            fill(lid + [38,-6,42,-10,45,-15, 39,-10,32,-11,26,-11-5*o,
                         7,4-35*o,-23,8-35*o,-34,5],0x30182b)
            line(lid,0x2a1629,2.3)
            line([31,-5,37,-9,36,-12,38,-16],0x2b172b,1.9)
            line([24,-7-6*o,28,-9-5*o,30,-13-4*o,31,-16-3*o],0x2b172b,1.6)
        }
    }

    private func fringe(_ turn: Double,_ s: Double) {
        let t = turn * 0.55
        let cap: [Double] = [-154,25,-176,-115,-105,-191,-7,-192,
                             105,-210,177,-113,147,11,
                             126,27,102,-4,82,-28,
                             95,0,94,66,59+t,93,
                             75,63,77,-15,39+t,-64,
                             51+t,-34,52+t,-8,30+t,-1,
                             34+t,-16,24+t,-27,12+t,-40,
                             14+t,-34,4+t,-16,-21+t,-12,
                             -40+t,-11,-64+t,-50,-75+t,-89,
                             -78+t,-28,-105+t,-10,-121,4,
                             -139,11,-135,87,-95+s,138,
                             -135,123,-161,78,-154,25]
        shade(cap,hair,ink)
        line([-152,19,-168,-104,-103,-178,-9,-191],0xffc37c,4.5)
        line([-148,11,-142,-100,-101,-129,-49,-163],0xffb772,2)
        shade([-54+t,-145, -53+t,-92,-53+t,-21,6+t+s,-4,
               -40+t,-2,-95+t,-75,-54+t,-145],
              [0x44374e,0x362840,0x251e35])
        line([-63+t,-106,-57+t,-38,-21+t,-15,13+t+s,0],ink,1.25)
        line([9+t,-169,55+t,-117,85+t,37,32+t+s,35],ink,2)
        line([7+t,-146,60+t,-63,13+t,2,-38+t,2],ink,1.35)
        line([-49+t,-156,-141,-84,-152,82,-79+s,157],ink,1.5)
        line([-116,17,-129,59,-71+s,149,-98+s,180],0x673849,1.1)
        line([-166,25,-225,-53,-120,-216,-36,-209],0xffb879,1.8)
        line([-180,23,-189,-93,-114,-205,1,-194],0xffd08b,1.8)
        shade([96,-53, 115,6,112,137,57+s,170,
               76+s,148,99,97,85,45, 73,15,77,-19,96,-53],
              [0x443147,0x2a1f39,0x604056],ink)
        line([95,-28,135,141,54+s,145,67+s,199],0x533044,1.6)
        for i in 0..<14 {
            let k = Double(i)
            line([6,-187,54+k*7,-176,115+k*4,-71,128+k*3,7],
                 i%2 == 0 ? 0x8a6573 : 0x19162b,1.2,0.35)
        }
        for i in 0..<13 {
            let k = Double(i)
            line([-6,-188,-39-k*7,-169,-103-k*5,-95,-110-k*3,-8],
                 i%2 == 0 ? 0xf5a67b : ink,1.1,0.29)
        }
        // Broken bands of reflected sunset light.
        for i in -8...8 {
            let k = Double(i)
            let x = k*15
            let y = -119 + 0.002*x*x + 2*sin(k*4)
            fill([x,y, x+1,y+10,x+4,y+12,x+9,y+15,
                  x+5,y+8,x+7,y+4,x+12,y+2],0xffc098,0.12)
        }
        flower(94+t,-58,1)
    }

    private func flower(_ x: Double,_ y: Double,_ size: Double) {
        layer(x,y,0.2) {
            c.scaleBy(x:size,y:size)
            ellipse(0,2,20,20,ink,0.39)
            for i in 0..<14 {
                layer(0,0,Double(i) * .pi / 7) {
                    ellipse(0,-13,3.7,11,teal ? 0xfff2e8 : 0xffb737)
                    line([0,-11,0,-12,0,-15,0,-18],teal ? 0xd7bdb7 : 0xd47220,0.9)
                }
            }
            ellipse(0,0,10,10,teal ? 0xed9932 : 0x784028)
            ellipse(-2,-2,6,6,teal ? 0xffc547 : 0xb86429)
            ellipse(-4,-4,2,2,0xffdd8a)
        }
    }
}
