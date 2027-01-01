import AppKit
import MetalKit

@main
struct Render {
    static func main() throws {
        let args = CommandLine.arguments
        let width = Int(args[1])!, height = Int(args[2])!, count = Int(args[3])!
        let start = Double(args[4])!
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let directory = root.appendingPathComponent("Live2D")
        guard let device = MTLCreateSystemDefaultDevice() else { throw AoiLive2D.Failure.metalUnavailable }
        let renderer = try AoiLive2D(device: device, directory: directory, teal: args.contains("--teal")) { file in
            let name = String(file.dropLast(4))
            let url = name == "AoiGaze" ? directory.appendingPathComponent(file)
                : root.appendingPathComponent("Aoi/Assets.xcassets/\(name).imageset/\(file)")
            guard let source = CGImageSourceCreateWithURL(url as CFURL,nil) else { return nil }
            return CGImageSourceCreateImageAtIndex(source,0,nil)
        }
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width,
                                                            height: height, mipmapped: false)
        desc.usage = .renderTarget
        desc.storageMode = .shared
        let target = device.makeTexture(descriptor: desc)!
        var pixels = Data(count: width * height * 4)
        for index in 0..<count {
            try autoreleasepool {
                let time = start + Double(index)/60
                let motion = AoiMotion(time: time, mode: .preview, elapsed: time)
                guard let frame = renderer.render(motion, into: target) else { throw AoiLive2D.Failure.metalUnavailable }
                frame.commit()
                frame.waitUntilCompleted()
                if let error = frame.error { throw error }
                pixels.withUnsafeMutableBytes { data in
                    target.getBytes(data.baseAddress!, bytesPerRow: width*4,
                                    from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
                }
                FileHandle.standardOutput.write(pixels)
            }
        }
    }
}
