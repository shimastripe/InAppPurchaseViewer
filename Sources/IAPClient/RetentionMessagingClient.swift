//
//  RetentionMessagingClient.swift
//  InAppPurchaseViewer
//

import AppStoreServerLibrary
import Dependencies
import IAPInterface

extension RetentionMessagingClient: DependencyKey {
    public static let liveValue: Self = {
        @Sendable
        func makeClient(_ credential: IAPEnvironment, _ environment: ServerEnvironment) throws
            -> AppStoreServerAPIClient
        {
            try AppStoreServerAPIClient(
                signingKey: credential.encodedKey, keyId: credential.keyID,
                issuerId: credential.issuerID, bundleId: credential.bundleID,
                environment: environment.toModel)
        }

        return .init(
            fetchRealtimeURL: { credential, environment in
                let client = try makeClient(credential, environment)
                let response = await client.getRealtimeURL()
                if case .failure(let failure) = response, failure.apiError == .realtimeUrlNotFound {
                    return nil
                }
                return try response.get().realtimeURL
            },
            configureRealtimeURL: { realtimeURL, credential, environment in
                let client = try makeClient(credential, environment)
                let request = try RealtimeUrlRequest(realtimeURL: realtimeURL)
                try await client.configureRealtimeURL(realtimeUrlRequest: request).get()
            },
            initiatePerformanceTest: { originalTransactionID, credential in
                let client = try makeClient(credential, .sandbox)
                let request = PerformanceTestRequest(originalTransactionId: originalTransactionID)
                return try await client.initiatePerformanceTest(performanceTestRequest: request)
                    .get()
            },
            fetchPerformanceTestResults: { requestID, credential in
                let client = try makeClient(credential, .sandbox)
                return try await client.getPerformanceTestResults(requestId: requestID).get()
            })
    }()
}

private extension APIResult {
    func get() throws -> T {
        switch self {
        case .success(let response):
            return response
        case .failure(let failure):
            throw AppStoreServerClient.AppStoreServerClientError(failure)
        }
    }
}
