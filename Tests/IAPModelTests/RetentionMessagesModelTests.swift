//
//  RetentionMessagesModelTests.swift
//  InAppPurchaseViewer
//

import Dependencies
import Foundation
import IAPInterface
import Testing

@testable import IAPModel

@MainActor
struct RetentionMessagesModelTests {
    private let credential = IAPEnvironment(
        bundleID: "com.example.app", issuerID: "issuer", keyID: "key", appAppleID: 1,
        encodedKey: "private-key")

    @Test
    func validatesMessageAndCopiesContentWithANewID() throws {
        var draft = RetentionMessageDraft()
        draft.header = String(repeating: "あ", count: 66)
        draft.body = String(repeating: "b", count: 144)
        #expect(draft.requestBody?.image == nil)
        #expect(draft.requestBody?.bulletPoints == nil)
        #expect(draft.requestBody != nil)
        draft.header += "a"
        #expect(draft.requestBody == nil)
        draft.header = "Header"
        draft.body += "b"
        #expect(draft.requestBody == nil)
        draft.body = "Body"

        draft.includesImage = true
        draft.headerAboveImage = true
        draft.image.identifier = UUID().uuidString
        #expect(draft.requestBody == nil)
        draft.image.altText = String(repeating: "c", count: 151)
        #expect(draft.requestBody == nil)
        draft.image.altText = "Photo"
        draft.addBullet()
        #expect(draft.requestBody == nil)
        draft.bullets[0].text = "Feature"
        draft.bullets[0].image.identifier = UUID().uuidString
        draft.bullets[0].image.altText = "Icon"
        let body = try #require(draft.requestBody)
        #expect(body.headerPosition == .aboveImage)
        #expect(body.bulletPoints?.first?.imageIdentifier == draft.bullets[0].image.imageID)

        var copy = RetentionMessageDraft(copying: body)
        #expect(copy.identifier != draft.identifier)
        #expect(copy.requestBody == body)
        copy.bullets[0].text = String(repeating: "a", count: 67)
        #expect(copy.requestBody == nil)
        for _ in 0 ..< 5 {
            copy.addBullet()
        }
        #expect(copy.bullets.count == 5)
    }

    @Test
    func submissionSurvivesRefreshFailureAndMergesLaterReviewStates() async throws {
        let messaging = RetentionMessagingModel(environment: .production)
        let messages = messaging.messages
        messages.compose()
        var draft = try #require(messages.editor)
        draft.header = "Keep your saved items"
        draft.body = "Your subscription includes access on all devices."
        let id = try #require(draft.identifier)
        let externalID = UUID()

        await withDependencies {
            $0[RetentionMessagingClient.self].uploadMessage = { messageID, body, _, environment in
                #expect(messageID == id)
                #expect(body.header == "Keep your saved items")
                #expect(environment == .production)
            }
            $0[RetentionMessagingClient.self].fetchMessages = { _, _ in
                throw URLError(.timedOut)
            }
        } operation: {
            await messaging.execute(action: .messages(.submit(draft)), credential: credential)
        }
        #expect(messages.editor == nil)
        #expect(messages.uploadState.value == id)
        #expect(messages.listState.presentsError != nil)
        #expect(messages.selectedMessage?.content == draft.requestBody)
        #expect(messages.selectedMessage?.status == nil)

        for state in ["PENDING", "APPROVED", "REJECTED", "NEW_STATE"] {
            await withDependencies {
                $0[RetentionMessagingClient.self].fetchMessages = { _, environment in
                    #expect(environment == .production)
                    return [
                        .init(messageIdentifier: externalID, messageState: .approved),
                        .init(messageIdentifier: id, rawMessageState: state),
                    ]
                }
            } operation: {
                await messaging.execute(action: .messages(.fetchMessages), credential: credential)
            }
            #expect(messages.items.map(\.id) == [id, externalID])
            #expect(messages.selectedMessage?.status?.rawMessageState == state)
            #expect(messages.selectedMessage?.content == draft.requestBody)
            #expect(messages.items.last?.content == nil)
        }

        messages.compose(copying: messages.selectedMessage?.content)
        var copy = try #require(messages.editor)
        #expect(messages.canSubmit(copy))
        copy.messageID = id.uuidString
        #expect(!messages.canSubmit(copy))
        copy.messageID = externalID.uuidString
        #expect(!messages.canSubmit(copy))
    }

    @Test
    func imagesAreScopedToTheirEnvironmentAndRole() async throws {
        let app = IAPModel()
        app.environment = .sandbox
        let messaging = app.retentionMessaging
        let icon = UUID()
        let photo = UUID()
        await withDependencies {
            $0[RetentionMessagingClient.self].fetchImages = { _, environment in
                #expect(environment == .sandbox)
                return [
                    .init(imageIdentifier: icon, imageSize: .bulletPoint, imageState: .pending),
                    .init(
                        imageIdentifier: photo, imageSize: .universalAsset, imageState: .approved),
                ]
            }
        } operation: {
            await messaging.execute(action: .messages(.fetchImages), credential: credential)
        }

        let messages = messaging.messages
        #expect(messages.image(for: icon)?.state == "PENDING")
        messages.compose()
        var draft = try #require(messages.editor)
        draft.header = "Header"
        draft.body = "Body"
        draft.includesImage = true
        draft.image.altText = "Photo"
        draft.image.identifier = icon.uuidString
        #expect(!messages.canSubmit(draft))
        draft.image.identifier = photo.uuidString
        draft.addBullet()
        draft.bullets[0].text = "Feature"
        draft.bullets[0].image.altText = "Icon"
        draft.bullets[0].image.identifier = photo.uuidString
        #expect(!messages.canSubmit(draft))
        draft.bullets[0].image.identifier = icon.uuidString
        #expect(messages.canSubmit(draft))

        app.environment = .production
        #expect(app.retentionMessaging.messages.images.isEmpty)
        #expect(app.retentionMessaging.messages.editor == nil)
        app.environment = .sandbox
        await withDependencies {
            $0[CredentialClient.self].remove = {}
            $0[RootCertificateClient.self].remove = {}
        } operation: {
            await app.execute(action: .removeAll)
        }
        #expect(app.retentionMessaging.messages.images.isEmpty)
        #expect(app.retentionMessaging.messages.editor == nil)
    }
}
