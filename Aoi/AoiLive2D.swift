import Foundation
import MetalKit

/// This renderer targets Aoi's normal-blend, unmasked MOC3 meshes. The two
/// manifests share the rig and differ only in the costume texture.
final class AoiLive2D {
    enum Failure: Error { case missingResource(String), invalidRig, metalUnavailable }

    private struct Manifest: Decodable {
        struct References: Decodable { let Moc: String; let Textures: [String] }
        let FileReferences: References
    }

    private final class Model {
        let pointer: OpaquePointer

        init(data: Data) throws {
            guard let pointer = data.withUnsafeBytes({ aoiCreate($0.baseAddress, $0.count) }) else {
                throw Failure.invalidRig
            }
            self.pointer = pointer
        }

        deinit { aoiDestroy(pointer) }
    }

    private struct Mesh {
        let index: Int32
        let uv, indices: MTLBuffer
        let texture: MTLTexture
    }

    let device: MTLDevice
    let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let model: Model
    private let meshes: [Mesh]
    private let parameters: [Int32]
    static var runtime: String { String(cString: aoiRuntime()) }

    init(device: MTLDevice, directory: URL, teal: Bool, texture: (String) -> CGImage?) throws {
        self.device = device
        let file = directory.appendingPathComponent(teal ? "Teal.model3.json" : "Aoi.model3.json")
        let refs = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: file)).FileReferences
        let model = try Model(data: Data(contentsOf: directory.appendingPathComponent(refs.Moc)))
        self.model = model
        let rig = model.pointer
        let names: [String] = ["ParamFocus", "ParamBreath", "ParamHairFront", "ParamEyeBallY", "ParamEyeLOpen",
                      "ParamEyeROpen", "ParamPenX", "ParamPenY", "ParamStroke", "ParamInk"]
        parameters = names.map { aoiParameter(rig, $0) }
        guard !parameters.contains(-1), aoiMeshCount(rig) > 0 else { throw Failure.invalidRig }
        let loader = MTKTextureLoader(device: device)
        let textures = try refs.Textures.map { name in
            guard let cg = texture(name) else { throw Failure.missingResource(name) }
            return try loader.newTexture(cgImage: cg, options: [.SRGB: false, .origin: MTKTextureLoader.Origin.topLeft])
        }
        let order = (0..<aoiMeshCount(rig)).sorted { aoiMesh(rig, $0).order < aoiMesh(rig, $1).order }
        meshes = try order.map { i in
            let mesh = aoiMesh(rig, i)
            guard mesh.vertexCount > 0, mesh.indexCount > 0, let uvs = mesh.uv, let offsets = mesh.indices,
                  textures.indices.contains(Int(mesh.texture)),
                  let uv = device.makeBuffer(bytes: uvs, length: Int(mesh.vertexCount)*8),
                  let indices = device.makeBuffer(bytes: offsets, length: Int(mesh.indexCount)*2)
            else { throw Failure.invalidRig }
            return Mesh(index: i, uv: uv, indices: indices, texture: textures[Int(mesh.texture)])
        }

        guard let queue = device.makeCommandQueue() else { throw Failure.metalUnavailable }
        self.queue = queue
        let library = try device.makeLibrary(source: Self.shader, options: nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "aoiVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "aoiPixel")
        let color = descriptor.colorAttachments[0]!
        color.pixelFormat = .bgra8Unorm
        color.isBlendingEnabled = true
        color.sourceRGBBlendFactor = .one
        color.sourceAlphaBlendFactor = .one
        color.destinationRGBBlendFactor = .oneMinusSourceAlpha
        color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
    }

    func render(_ motion: AoiMotion, into target: MTLTexture) -> MTLCommandBuffer? {
        let values: [Double] = [motion.focus, (motion.breath + 1)/2, motion.hair, motion.gaze,
                      motion.eyeOpen, motion.eyeOpen, motion.tip.x - AoiMotion.pencil.x,
                      motion.tip.y - AoiMotion.pencil.y, motion.stroke, motion.inkOpacity]
        let rig = model.pointer
        for (key, value) in zip(parameters, values) { aoiSet(rig, key, Float(value)) }
        aoiUpdate(rig)

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        guard let buffer = queue.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        encoder.setRenderPipelineState(pipeline)
        let w = Float(target.width), h = Float(target.height)
        let scale = max(w/872, h/1804)
        var projection = SIMD2<Float>(2*scale/w, 2*scale/h)
        encoder.setVertexBytes(&projection, length: 8, index: 2)
        for mesh in meshes {
            var frame = aoiMesh(rig, mesh.index)
            if frame.opacity <= 0 { continue }
            // Core reuses its positions on the next update. Copy them before submission.
            guard let positions = frame.positions,
                  let snapshot = device.makeBuffer(bytes: positions, length: Int(frame.vertexCount)*8)
            else { encoder.endEncoding(); return nil }
            encoder.setVertexBuffer(snapshot, offset: 0, index: 0)
            encoder.setVertexBuffer(mesh.uv, offset: 0, index: 1)
            encoder.setFragmentTexture(mesh.texture, index: 0)
            encoder.setFragmentBytes(&frame.opacity, length: 4, index: 0)
            encoder.drawIndexedPrimitives(type: .triangle, indexCount: Int(frame.indexCount),
                                          indexType: .uint16, indexBuffer: mesh.indices, indexBufferOffset: 0)
        }
        encoder.endEncoding()
        return buffer
    }

    private static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct Vertex { float4 position [[position]]; float2 uv; };
    vertex Vertex aoiVertex(uint id [[vertex_id]], device const float2 *p [[buffer(0)]],
                            device const float2 *uv [[buffer(1)]], constant float2 &scale [[buffer(2)]]) {
        return {float4(p[id] * scale, 0, 1), float2(uv[id].x, 1 - uv[id].y)};
    }
    fragment float4 aoiPixel(Vertex v [[stage_in]], texture2d<float> atlas [[texture(0)]],
                             constant float &opacity [[buffer(0)]]) {
        constexpr sampler sampleUV(filter::linear, address::clamp_to_edge);
        return atlas.sample(sampleUV, v.uv) * opacity;
    }
    """
}
