//
//  RetentionMessageDraft.swift
//  InAppPurchaseViewer
//

import Foundation
import IAPInterface

public struct RetentionMessageDraft: Identifiable, Equatable, Sendable {
    public struct Image: Equatable, Sendable {
        public var identifier = ""
        public var altText = ""

        public var imageID: UUID? {
            UUID(uuidString: identifier.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        fileprivate var validatedID: UUID? {
            guard !altText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            return imageID
        }
    }

    public struct Bullet: Identifiable, Equatable, Sendable {
        public let id: UUID
        public var text = ""
        public var image = Image()
    }

    public static let maxBullets = 5
    public static let headerLimit = 66
    public static let bodyLimit = 144
    public static let altTextLimit = 150
    public static let bulletLimit = 66

    public let id: UUID
    public var messageID: String
    public var header = ""
    public var body = ""
    public var includesImage = false
    public var image = Image()
    public var headerAboveImage = false
    public var bullets: [Bullet] = []

    public init(copying message: RetentionMessageBody? = nil) {
        let id = UUID()
        self.id = id
        messageID = id.uuidString
        guard let message else { return }
        header = message.header
        body = message.body
        if let source = message.image {
            includesImage = true
            image = Image(identifier: source.imageIdentifier.uuidString, altText: source.altText)
            headerAboveImage = message.headerPosition == .aboveImage
        }
        bullets = (message.bulletPoints ?? []).map { point in
            Bullet(
                id: UUID(), text: point.text,
                image: Image(identifier: point.imageIdentifier.uuidString, altText: point.altText))
        }
    }

    public mutating func addBullet() {
        guard bullets.count < Self.maxBullets else { return }
        bullets.append(Bullet(id: UUID()))
    }

    public mutating func removeBullet(id: UUID) {
        bullets.removeAll { $0.id == id }
    }

    // SwiftUI can still read or write a field while its row is being removed.
    public subscript(bulletID id: UUID) -> Bullet {
        get { bullets.first { $0.id == id } ?? Bullet(id: id) }
        set {
            guard newValue.id == id, let index = bullets.firstIndex(where: { $0.id == id }) else {
                return
            }
            bullets[index] = newValue
        }
    }

    public var identifier: UUID? {
        UUID(uuidString: messageID.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    public var requestBody: RetentionMessageBody? {
        guard !header.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return nil }

        // Use the SDK's validating initializers, including its Unicode scalar limits.
        do {
            var attachment: RetentionMessageImage?
            if includesImage {
                guard let imageID = image.validatedID else { return nil }
                attachment = try .init(imageIdentifier: imageID, altText: image.altText)
            }
            var points: [RetentionBulletPoint] = []
            for bullet in bullets {
                guard !bullet.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    let imageID = bullet.image.validatedID
                else { return nil }
                points.append(
                    try .init(
                        altText: bullet.image.altText, imageIdentifier: imageID, text: bullet.text))
            }
            return try .init(
                header: header, body: body, image: attachment,
                bulletPoints: points.isEmpty ? nil : points,
                headerPosition: includesImage && headerAboveImage ? .aboveImage : nil)
        } catch {
            return nil
        }
    }
}
