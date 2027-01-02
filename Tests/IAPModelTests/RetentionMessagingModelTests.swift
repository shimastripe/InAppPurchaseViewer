//
//  RetentionMessagingModelTests.swift
//  InAppPurchaseViewer
//

import Dependencies
import Foundation
import IAPInterface
import Testing

@testable import IAPModel

@MainActor
struct RetentionMessagingModelTests {
    private let credential = IAPEnvironment(
        bundleID: "com.example.app", issuerID: "issuer", keyID: "key", appAppleID: 1,
        encodedKey: "private-key")

    @Test
    func realtimeURLsStayInTheirOwnEnvironment() async {
        let credential = self.credential
        let sandboxURL = "https://sandbox.example.com/retention"
        let productionURL = "https://example.com/retention"

        await withDependencies {
            $0[CredentialClient.self].get = { credential }
            $0[RetentionMessagingClient.self].fetchRealtimeURL = { _, environment in
                environment == .sandbox ? sandboxURL : nil
            }
            $0[RetentionMessagingClient.self].configureRealtimeURL = { url, _, environment in
                #expect(environment == .production)
                #expect(url == productionURL)
            }
        } operation: {
            let model = IAPModel()
            await model.execute(action: .getCredential)
            model.environment = .sandbox
            await model.execute(
                action: .retentionMessaging(.fetchRealtimeURL, environment: .sandbox))
            #expect(model.retentionMessaging.realtimeURL == sandboxURL)

            model.environment = .production
            #expect(model.retentionMessaging.realtimeURL.isEmpty)
            await model.execute(
                action: .retentionMessaging(.fetchRealtimeURL, environment: .production))
            #expect(model.retentionMessaging.realtimeURLState == .success(nil))

            model.retentionMessaging.realtimeURL = " \(productionURL)\n"
            await model.execute(
                action: .retentionMessaging(
                    .configureRealtimeURL(productionURL), environment: .sandbox))
            #expect(model.retentionMessaging.realtimeURLState == .success(nil))
            await model.execute(
                action: .retentionMessaging(
                    .configureRealtimeURL(productionURL), environment: .production))
            #expect(model.retentionMessaging.realtimeURLState == .success(productionURL))

            model.environment = .sandbox
            #expect(model.retentionMessaging.realtimeURLState == .success(sandboxURL))
        }
    }

    @Test
    func validatesHTTPSAndLengthBeforeSubmitting() async {
        let model = RetentionMessagingModel(environment: .sandbox)
        let prefix = "https://example.com/"
        let maximumURL = prefix + String(repeating: "a", count: 256 - prefix.count)
        model.realtimeURL = maximumURL
        #expect(model.validatedURL == maximumURL)
        let invalidURLs = [
            "", "http://example.com", "https://", "https://bad host", maximumURL + "a",
        ]
        for invalid in invalidURLs {
            model.realtimeURL = invalid
            #expect(model.validatedURL == nil)
            await model.execute(action: .configureRealtimeURL(invalid), credential: credential)
            #expect(model.realtimeURLState == .waiting)
        }
    }

    @Test
    func failedSubmissionPreservesTheDraftForRetry() async {
        let model = RetentionMessagingModel(environment: .sandbox)
        let url = "https://sandbox.example.com/retention"
        model.realtimeURL = url

        await withDependencies {
            $0[RetentionMessagingClient.self].configureRealtimeURL = { _, _, _ in
                throw URLError(.timedOut)
            }
        } operation: {
            await model.execute(action: .configureRealtimeURL(url), credential: credential)
            #expect(model.realtimeURL == url)
            #expect(model.realtimeURLState.presentsError != nil)
        }
        await withDependencies {
            $0[RetentionMessagingClient.self].configureRealtimeURL = { _, _, environment in
                #expect(environment == .sandbox)
            }
        } operation: {
            await model.execute(action: .configureRealtimeURL(url), credential: credential)
            #expect(model.realtimeURLState == .success(url))
        }
    }

    @Test
    func sandboxTestUsesOriginalTransactionAndReturnedRequestID() async {
        let requestID = UUID()
        let preview = RetentionMessagingClient.previewValue
        await withDependencies {
            $0[RetentionMessagingClient.self] = preview
            $0[RetentionMessagingClient.self].initiatePerformanceTest = {
                transactionID, credential in
                #expect(transactionID == "1000000000000001")
                var test = try await preview.initiatePerformanceTest(
                    originalTransactionID: transactionID, credential: credential)
                test.requestId = requestID
                return test
            }
            $0[RetentionMessagingClient.self].fetchPerformanceTestResults = { id, credential in
                #expect(id == requestID)
                return try await preview.fetchPerformanceTestResults(
                    requestID: id, credential: credential)
            }
        } operation: {
            let model = RetentionMessagingModel(environment: .sandbox)
            await model.execute(action: .fetchRealtimeURL, credential: credential)
            let savedURL = model.realtimeURL
            model.originalTransactionID = "  "
            #expect(!model.canInitiatePerformanceTest)
            model.originalTransactionID = " 1000000000000001 "
            model.realtimeURL = "https://unsaved.example.com"
            #expect(!model.canInitiatePerformanceTest)
            model.realtimeURL = savedURL
            await model.execute(action: .initiatePerformanceTest, credential: credential)
            #expect(model.testRequestID == requestID)
            #expect(model.requestCandidates.first?.originalTransactionID == "1000000000000001")
            #expect(model.resultsState == .waiting)

            await model.execute(action: .fetchPerformanceTestResults, credential: credential)
            #expect(model.resultsState.value?.result == .pass)
            model.requestID = "invalid"
            #expect(model.testRequestID == nil)
            #expect(model.resultsState == .waiting)

            await model.execute(action: .initiatePerformanceTest, credential: credential)
            #expect(model.requestCandidates.map(\.requestID) == [requestID])
        }
    }

    @Test
    func recentRequestsKeepSeparateRunsUntilSettingsAreRemoved() async throws {
        try await withDependencies {
            $0[RetentionMessagingClient.self] = .previewValue
            $0[CredentialClient.self].remove = {}
            $0[RootCertificateClient.self].remove = {}
        } operation: {
            let model = IAPModel()
            model.environment = .sandbox
            let sandbox = model.retentionMessaging
            sandbox.originalTransactionID = "1000000000000001"
            await sandbox.execute(action: .initiatePerformanceTest, credential: credential)
            let first = try #require(sandbox.testRequestID)
            await sandbox.execute(action: .initiatePerformanceTest, credential: credential)
            let second = try #require(sandbox.testRequestID)

            model.environment = .production
            #expect(model.retentionMessaging.requestCandidates.isEmpty)
            model.environment = .sandbox
            let candidates = model.retentionMessaging.requestCandidates
            #expect(candidates.map(\.requestID) == [second, first])

            await sandbox.execute(action: .fetchPerformanceTestResults, credential: credential)
            #expect(sandbox.resultsState.value != nil)
            sandbox.requestID = first.uuidString
            #expect(sandbox.resultsState == .waiting)
            sandbox.requestID = UUID().uuidString
            #expect(sandbox.requestCandidates == candidates)

            await model.execute(action: .removeAll)
            #expect(model.retentionMessaging.requestCandidates.isEmpty)
        }
    }

    @Test
    func productionRejectsBothPerformanceTestActions() async {
        let model = RetentionMessagingModel(environment: .production)
        model.originalTransactionID = "1000000000000001"
        model.requestID = UUID().uuidString
        await model.execute(action: .initiatePerformanceTest, credential: credential)
        await model.execute(action: .fetchPerformanceTestResults, credential: credential)
        #expect(model.performanceTestState == .waiting)
        #expect(model.resultsState == .waiting)
    }
}
