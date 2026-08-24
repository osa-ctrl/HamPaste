// One-off tool: lifts the main subject out of a flat-background image and
// writes a transparent PNG, using the same on-device Vision model behind
// Preview's "Copy Subject" / macOS's background-removal features.
//
// Usage: swift Scripts/remove-background.swift <input.png> <output.png>
import AppKit
import CoreImage
import Foundation
import Vision

func removeBackground(inputPath: String, outputPath: String) throws {
    guard
        let nsImage = NSImage(contentsOfFile: inputPath),
        let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil)
    else {
        throw NSError(domain: "remove-background", code: 1, userInfo: [NSLocalizedDescriptionKey: "couldn't load \(inputPath)"])
    }

    let request = VNGenerateForegroundInstanceMaskRequest()
    let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
    try handler.perform([request])

    guard let result = request.results?.first else {
        throw NSError(domain: "remove-background", code: 2, userInfo: [NSLocalizedDescriptionKey: "no foreground instance found in \(inputPath)"])
    }

    let maskedPixelBuffer = try result.generateMaskedImage(
        ofInstances: result.allInstances,
        from: handler,
        croppedToInstancesExtent: false
    )

    let ciImage = CIImage(cvPixelBuffer: maskedPixelBuffer)
    let context = CIContext()
    guard let outputCGImage = context.createCGImage(ciImage, from: ciImage.extent) else {
        throw NSError(domain: "remove-background", code: 3, userInfo: [NSLocalizedDescriptionKey: "couldn't render output for \(inputPath)"])
    }

    let rep = NSBitmapImageRep(cgImage: outputCGImage)
    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "remove-background", code: 4, userInfo: [NSLocalizedDescriptionKey: "couldn't encode PNG for \(inputPath)"])
    }
    try pngData.write(to: URL(fileURLWithPath: outputPath))
}

let args = CommandLine.arguments
guard args.count == 3 else {
    FileHandle.standardError.write("Usage: swift remove-background.swift <input.png> <output.png>\n".data(using: .utf8)!)
    exit(1)
}

do {
    try removeBackground(inputPath: args[1], outputPath: args[2])
    print("wrote \(args[2])")
} catch {
    FileHandle.standardError.write("Error: \(error.localizedDescription)\n".data(using: .utf8)!)
    exit(1)
}
