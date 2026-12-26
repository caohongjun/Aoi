import AppKit

@main
struct Render {
    static func main() throws {
        let args = CommandLine.arguments
        let w = Int(args[1])!
        let h = Int(args[2])!
        let frameCount = Int(args[3])!
        let start = Double(args[4])!
        let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let art = AoiArtwork(teal: args.contains("--teal")) { name in
            let url = directory.appendingPathComponent("Aoi/Assets.xcassets/\(name).imageset/\(name).png")
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            return CGImageSourceCreateImageAtIndex(source, 0, nil)
        }!
        let space = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,space:space,
                            bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        let scale = Double(w)/872
        ctx.translateBy(x:0,y:Double(h))
        ctx.scaleBy(x:scale,y:-scale)
        if h < w*2 { ctx.translateBy(x:0,y: -138) }
        for frame in 0..<frameCount {
            autoreleasepool {
                let time = start + Double(frame)/30
                AoiPainter(c:ctx,m:AoiMotion(time:time,mode:.preview,elapsed:time),art:art).draw()
                FileHandle.standardOutput.write(Data(bytes:ctx.data!,count:w*h*4))
            }
        }
    }
}
