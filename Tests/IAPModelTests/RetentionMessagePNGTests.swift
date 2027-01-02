//
//  RetentionMessagePNGTests.swift
//  InAppPurchaseViewer
//

import CoreGraphics
import Dependencies
import Foundation
import IAPInterface
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import IAPModel

struct RetentionMessagePNGTests {
    @Test
    func validatesDimensionsForEachImageRole() throws {
        for height in [160, 2160] {
            let size = try RetentionMessagePNG.imageSize(
                width: 3840, height: height, forBullet: false)
            #expect(size == .fullSize)
        }
        let universal = try RetentionMessagePNG.imageSize(
            width: 5244, height: 2950, forBullet: false)
        #expect(universal == .universalAsset)
        for (width, height, forBullet) in [
            (3840, 159, false), (3840, 2161, false), (5244, 2949, false),
            (1024, 1024, false), (3840, 160, true), (1024, 1023, true),
        ] {
            #expect(throws: RetentionMessagePNG.ValidationError.wrongDimensions) {
                try RetentionMessagePNG.imageSize(
                    width: width, height: height, forBullet: forBullet)
            }
        }
    }

    @Test
    func rejectsInvalidDataAndTransparentPixels() throws {
        #expect(throws: RetentionMessagePNG.ValidationError.invalidPNG) {
            try RetentionMessagePNG(data: Data("invalid".utf8), filename: "a.png", forBullet: true)
        }
        let data = try Self.makeIcon(transparent: true)
        #expect(throws: RetentionMessagePNG.ValidationError.transparency) {
            try RetentionMessagePNG(data: data, filename: "a.png", forBullet: true)
        }
    }

    @Test
    @MainActor
    func uploadsOpaquePNGAndKeepsTheIDUntilTheImageIsListed() async throws {
        let data = try Self.makeIcon(transparent: false)
        let png = try RetentionMessagePNG(data: data, filename: "a.png", forBullet: true)
        let credential = IAPEnvironment(
            bundleID: "com.example.app", issuerID: "issuer", keyID: "key", appAppleID: 1,
            encodedKey: "private-key")
        let messaging = RetentionMessagingModel(environment: .sandbox)
        messaging.messages.compose()
        let editorID = try #require(messaging.messages.editor?.id)
        await withDependencies {
            $0[RetentionMessagingClient.self].uploadImage = { id, bytes, size, _, environment in
                #expect(id == png.id)
                #expect(bytes == data)
                #expect(size == .bulletPoint)
                #expect(environment == .sandbox)
            }
            $0[RetentionMessagingClient.self].fetchImages = { _, _ in [] }
        } operation: {
            await messaging.execute(
                action: .messages(.uploadImage(png, editorID: editorID)), credential: credential)
        }
        #expect(messaging.messages.imageUploadState.value == png.id)
        #expect(messaging.messages.image(for: png.id)?.size == .bulletPoint)
        #expect(messaging.messages.image(for: png.id)?.state == nil)
    }

    private static func makeIcon(transparent: Bool) throws -> Data {
        let context = try #require(
            CGContext(
                data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
        if transparent {
            context.clear(CGRect(x: 10, y: 10, width: 1, height: 1))
        }
        let image = try #require(context.makeImage())
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(
                data as CFMutableData, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        try #require(CGImageDestinationFinalize(destination))
        return data as Data
    }
}
