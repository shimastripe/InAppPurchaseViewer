//
//  RetentionMessagePNG.swift
//  InAppPurchaseViewer
//

import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import IAPInterface
import ImageIO
import UniformTypeIdentifiers

public struct RetentionMessagePNG: Identifiable, Sendable {
    public enum ValidationError: LocalizedError, Equatable {
        case invalidPNG
        case wrongDimensions
        case transparency

        public var errorDescription: String? {
            switch self {
            case .invalidPNG:
                "Choose a valid PNG image."
            case .wrongDimensions:
                "Use a 3840 × 160–2160 or 5244 × 2950 PNG for a message, or 1024 × 1024 for a bullet point."
            case .transparency:
                "The PNG contains transparent pixels. Choose an opaque image."
            }
        }
    }

    public let id = UUID()
    public let filename: String
    public let size: RetentionImageSize
    public let width: Int
    public let height: Int
    let data: Data

    public static func load(url: URL, forBullet: Bool) async throws -> Self {
        try await Task.detached(priority: .userInitiated) {
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped { url.stopAccessingSecurityScopedResource() }
            }
            return try Self(
                data: Data(contentsOf: url), filename: url.lastPathComponent, forBullet: forBullet)
        }.value
    }

    init(data: Data, filename: String, forBullet: Bool) throws {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            CGImageSourceGetType(source) as String? == UTType.png.identifier,
            CGImageSourceGetCount(source) == 1,
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { throw ValidationError.invalidPNG }

        size = try Self.imageSize(width: width, height: height, forBullet: forBullet)
        guard let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
            CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
        else { throw ValidationError.invalidPNG }
        guard Self.isOpaque(image) else { throw ValidationError.transparency }

        self.filename = filename
        self.width = width
        self.height = height
        self.data = data
    }

    static func imageSize(width: Int, height: Int, forBullet: Bool) throws -> RetentionImageSize {
        switch (forBullet, width, height) {
        case (true, 1024, 1024): .bulletPoint
        case (false, 3840, 160 ... 2160): .fullSize
        case (false, 5244, 2950): .universalAsset
        default: throw ValidationError.wrongDimensions
        }
    }

    private static func isOpaque(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: return true
        default: break
        }
        // An alpha channel is valid if every pixel is fully opaque.
        let input = CIImage(cgImage: image)
        let filter = CIFilter.areaMinimumAlpha()
        filter.inputImage = input
        filter.extent = input.extent
        guard let output = filter.outputImage else { return false }
        let context = CIContext(options: [.workingFormat: CIFormat.RGBAf.rawValue])
        var pixel = SIMD4<Float>.zero
        context.render(
            output, toBitmap: &pixel, rowBytes: MemoryLayout<SIMD4<Float>>.stride,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1), format: .RGBAf, colorSpace: nil)
        return pixel.w == 1
    }
}
