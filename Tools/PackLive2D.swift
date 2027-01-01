import Foundation

/// Export the same 12-second preview for Cubism Viewer. iOS evaluates the curves
/// in real time so focus and return can be triggered independently.
@main
struct PackLive2D {
    static func main() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let source = root.appendingPathComponent("Live2D")
        let out = URL(fileURLWithPath: CommandLine.arguments[1])
        let fm = FileManager.default
        func save(_ contents: [String: Any], _ name: String) throws {
            let data = try JSONSerialization.data(withJSONObject: contents, options: [.sortedKeys])
            try data.write(to: out.appendingPathComponent(name))
        }
        try fm.copyItem(at: source.appendingPathComponent("Aoi.moc3"), to: out.appendingPathComponent("Aoi.moc3"))
        for name in ["Aoi", "Teal"] {
            let file = name + ".model3.json"
            let data = try Data(contentsOf: source.appendingPathComponent(file))
            var manifest = try JSONSerialization.jsonObject(with: data) as! [String: Any]
            var refs = manifest["FileReferences"] as! [String: Any]
            for texture in refs["Textures"] as! [String] {
                let target = out.appendingPathComponent(texture)
                if fm.fileExists(atPath: target.path) { continue }
                let asset = String(texture.dropLast(4))
                let original = asset == "AoiGaze" ? source.appendingPathComponent(texture)
                    : root.appendingPathComponent("Aoi/Assets.xcassets/\(asset).imageset/\(texture)")
                try fm.copyItem(at: original, to: target)
            }
            refs["Motions"] = ["Idle": [["File": "Aoi.motion3.json"]]]
            manifest["FileReferences"] = refs
            try save(manifest, file)
        }
        let ids = ["ParamFocus","ParamBreath","ParamHairFront","ParamEyeBallY","ParamEyeLOpen",
                   "ParamEyeROpen","ParamPenX","ParamPenY","ParamStroke","ParamInk"]
        let count = Int(AoiMotion.loop * 60)
        var segments = Array(repeating: [Double](), count: ids.count)
        for i in 0...count {
            let t = Double(i)/60
            let m = AoiMotion(time: t, mode: .preview, elapsed: t)
            let values: [Double] = [m.focus, (m.breath+1)/2, m.hair, m.gaze, m.eyeOpen, m.eyeOpen,
                                    m.tip.x-AoiMotion.pencil.x, m.tip.y-AoiMotion.pencil.y, m.stroke, m.inkOpacity]
            for j in ids.indices {
                if i > 0 { segments[j].append(0) }
                segments[j].append(t)
                segments[j].append(values[j])
            }
        }
        let meta: [String: Any] = ["Duration": AoiMotion.loop, "Fps": 60, "Loop": true, "AreBeziersRestricted": true,
                                   "CurveCount": ids.count, "TotalSegmentCount": count * ids.count,
                                   "TotalPointCount": (count+1)*ids.count, "UserDataCount": 0, "TotalUserDataSize": 0]
        let curves: [[String: Any]] = ids.indices.map { ["Target": "Parameter", "Id": ids[$0], "Segments": segments[$0]] }
        try save(["Version": 3, "Meta": meta, "Curves": curves], "Aoi.motion3.json")
    }
}
