// Frames from a video, one every `step` seconds, as JPEGs named frame-00000.jpg, frame-00001.jpg, …
//
//   xcrun swift Scripts/video_frames.swift <video> <out folder> [step seconds, default 0.05] [max width, default 603]
//
// Each frame is the one showing at that moment (no tolerance), so a cut shows as one big change between two frames.
import AVFoundation
import Foundation
import ImageIO
import UniformTypeIdentifiers

let arguments = CommandLine.arguments
guard arguments.count >= 3 else {
    FileHandle.standardError.write(Data("Usage: xcrun swift Scripts/video_frames.swift <video> <out folder> [step] [max width]\n".utf8))
    exit(64)
}
let video = URL(fileURLWithPath: arguments[1])
let folder = URL(fileURLWithPath: arguments[2], isDirectory: true)
let step = arguments.count > 3 ? Double(arguments[3]) ?? 0.05 : 0.05
let width = arguments.count > 4 ? Double(arguments[4]) ?? 603 : 603

func frames() async throws -> Int {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let asset = AVURLAsset(url: video)
    let duration = try await asset.load(.duration).seconds
    let generator = AVAssetImageGenerator(asset: asset)
    generator.requestedTimeToleranceBefore = .zero
    generator.requestedTimeToleranceAfter = .zero
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: width, height: 4 * width)
    var index = 0
    while Double(index) * step < duration {
        let (image, _) = try await generator.image(at: CMTime(seconds: Double(index) * step, preferredTimescale: 600))
        let url = folder.appendingPathComponent(String(format: "frame-%05d.jpg", index))
        guard let out = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(out, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(out) else { throw CocoaError(.fileWriteUnknown) }
        index += 1
    }
    return index
}

do {
    let count = try await frames()
    print("\(count) frames, \(step) s apart, in \(folder.path)")
} catch {
    FileHandle.standardError.write(Data("video_frames.swift: \(error)\n".utf8))
    exit(1)
}
