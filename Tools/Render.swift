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
        let url = directory.appendingPathComponent("Aoi/Assets.xcassets/EmptyStudio.imageset/EmptyStudio.png")
        let source = CGImageSourceCreateWithURL(url as CFURL,nil)!
        let bg = CGImageSourceCreateImageAtIndex(source,0,nil)!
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
                ctx.saveGState()
                ctx.translateBy(x:0,y:1804)
                ctx.scaleBy(x:1,y:-1)
                ctx.draw(bg,in:CGRect(x:0,y:0,width:872,height:1804))
                ctx.restoreGState()
                AoiPainter(c:ctx,m:AoiMotion(time:time,mode:.preview,elapsed:time),teal:args.contains("--teal")).draw()
                FileHandle.standardOutput.write(Data(bytes:ctx.data!,count:w*h*4))
            }
        }
    }
}
