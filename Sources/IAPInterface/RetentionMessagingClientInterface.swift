//
//  RetentionMessagingClientInterface.swift
//  InAppPurchaseViewer
//

import Dependencies
import DependenciesMacros
import Foundation

@DependencyClient
public struct RetentionMessagingClient: Sendable {

    public var fetchMessages:
        @Sendable (_ credential: IAPEnvironment, _ environment: ServerEnvironment)
            async throws -> [RetentionMessageStatus]

    public var uploadMessage:
        @Sendable (
            _ messageID: UUID, _ message: RetentionMessageBody,
            _ credential: IAPEnvironment, _ environment: ServerEnvironment
        ) async throws -> Void

    public var fetchImages:
        @Sendable (_ credential: IAPEnvironment, _ environment: ServerEnvironment)
            async throws -> [RetentionImageStatus]

    public var uploadImage:
        @Sendable (
            _ imageID: UUID, _ data: Data, _ size: RetentionImageSize,
            _ credential: IAPEnvironment, _ environment: ServerEnvironment
        ) async throws -> Void

    /// A nil URL means the endpoint hasn't been configured in this environment.
    public var fetchRealtimeURL:
        @Sendable (_ credential: IAPEnvironment, _ environment: ServerEnvironment)
            async throws -> String?

    public var configureRealtimeURL:
        @Sendable (
            _ realtimeURL: String, _ credential: IAPEnvironment, _ environment: ServerEnvironment
        ) async throws -> Void

    public var initiatePerformanceTest:
        @Sendable (_ originalTransactionID: String, _ credential: IAPEnvironment)
            async throws -> PerformanceTestResponse

    public var fetchPerformanceTestResults:
        @Sendable (_ requestID: UUID, _ credential: IAPEnvironment)
            async throws -> PerformanceTestResultResponse
}

extension RetentionMessagingClient: TestDependencyKey {
    public static let testValue = Self()
    public static let previewValue: Self = {
        let sandboxURL = "https://sandbox.example.com/retention"
        let messageID = UUID()
        let secondMessageID = UUID()
        let images: [RetentionImageStatus] = [
            .init(imageIdentifier: UUID(), imageSize: .fullSize, imageState: .approved),
            .init(imageIdentifier: UUID(), imageSize: .bulletPoint, imageState: .approved),
        ]
        let config = PerformanceTestConfig(
            maxConcurrentRequests: 10, responseTimeThreshold: 700, successRateThreshold: 95,
            totalDuration: 60_000, totalRequests: 100)
        return .init(
            fetchMessages: { _, environment in
                [
                    .init(messageIdentifier: messageID, messageState: .approved),
                    .init(
                        messageIdentifier: secondMessageID,
                        messageState: environment == .sandbox ? .approved : .pending),
                ]
            },
            uploadMessage: { _, _, _, _ in },
            fetchImages: { _, _ in images },
            uploadImage: { _, _, _, _, _ in },
            fetchRealtimeURL: { _, environment in
                environment == .sandbox ? sandboxURL : nil
            },
            configureRealtimeURL: { _, _, _ in },
            initiatePerformanceTest: { _, _ in
                .init(config: config, requestId: UUID())
            },
            fetchPerformanceTestResults: { _, _ in
                .init(
                    config: config, failures: [:], numPending: 0,
                    responseTimes: .init(average: 120, p50: 110, p90: 180, p95: 200, p99: 250),
                    result: .pass, successRate: 100, target: sandboxURL)
            })
    }()
}
