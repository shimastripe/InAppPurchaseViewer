//
//  RetentionMessagingModel.swift
//  InAppPurchaseViewer
//

import Dependencies
import Foundation
import IAPInterface
import Observation

@MainActor
@Observable
public final class RetentionMessagingModel {
    public enum Action {
        case fetchRealtimeURL
        case configureRealtimeURL(String)
        case initiatePerformanceTest
        case fetchPerformanceTestResults
        case messages(RetentionMessagesModel.Action)
    }

    public struct RequestCandidate: Equatable, Sendable {
        public let requestID: UUID
        public let originalTransactionID: String
    }

    public let environment: ServerEnvironment
    public let messages = RetentionMessagesModel()
    public var realtimeURL = ""
    public var originalTransactionID = ""
    public private(set) var requestCandidates: [RequestCandidate] = []
    public var requestID = "" {
        didSet {
            if requestID != oldValue, !resultsState.isLoading {
                resultsState.clear()
            }
        }
    }

    public private(set) var realtimeURLState: LoadingViewState<String?> = .waiting
    public private(set) var performanceTestState: LoadingViewState<PerformanceTestResponse> =
        .waiting
    public private(set) var resultsState: LoadingViewState<PerformanceTestResultResponse> = .waiting

    nonisolated init(environment: ServerEnvironment) {
        self.environment = environment
    }

    public var isLoading: Bool {
        realtimeURLState.isLoading || performanceTestState.isLoading || resultsState.isLoading
    }

    public var validatedURL: String? {
        let value = realtimeURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.hasPrefix("https://"), value.unicodeScalars.count <= 256,
            let url = URL(string: value, encodingInvalidCharacters: false),
            url.host()?.isEmpty == false
        else { return nil }
        return value
    }

    public var canInitiatePerformanceTest: Bool {
        guard environment == .sandbox, !trimmedTransactionID.isEmpty else { return false }

        // Apple tests the saved endpoint, never the draft in the text field.
        if case .success(let savedURL) = realtimeURLState {
            return savedURL != nil && savedURL == validatedURL
        }
        return realtimeURL.isEmpty
    }

    public var testRequestID: UUID? {
        UUID(uuidString: requestID.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private var trimmedTransactionID: String {
        originalTransactionID.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func execute(action: Action, credential: IAPEnvironment) async {
        @Dependency(RetentionMessagingClient.self) var client

        switch action {
        case .messages(let action):
            await messages.execute(action: action, credential: credential, environment: environment)
        case _ where isLoading:
            return
        case .fetchRealtimeURL:
            realtimeURLState.restartLoading()
            do {
                let url = try await client.fetchRealtimeURL(
                    credential: credential, environment: environment)
                realtimeURL = url ?? ""
                realtimeURLState.finishLoading(url)
            } catch {
                realtimeURLState.failLoading(
                    with: .requestError(message: error.localizedDescription))
            }
        case .configureRealtimeURL(let url):
            guard url == validatedURL else { return }
            realtimeURLState.restartLoading()
            do {
                try await client.configureRealtimeURL(
                    realtimeURL: url, credential: credential, environment: environment)
                realtimeURL = url
                realtimeURLState.finishLoading(url)
            } catch {
                realtimeURLState.failLoading(
                    with: .requestError(message: error.localizedDescription))
            }
        case .initiatePerformanceTest:
            guard canInitiatePerformanceTest else { return }
            let transactionID = trimmedTransactionID
            performanceTestState.restartLoading()
            do {
                let test = try await client.initiatePerformanceTest(
                    originalTransactionID: transactionID, credential: credential)
                requestCandidates.removeAll { $0.requestID == test.requestId }
                requestCandidates.insert(
                    .init(requestID: test.requestId, originalTransactionID: transactionID), at: 0)
                requestID = test.requestId.uuidString
                performanceTestState.finishLoading(test)
            } catch {
                performanceTestState.failLoading(
                    with: .requestError(message: error.localizedDescription))
            }
        case .fetchPerformanceTestResults:
            guard environment == .sandbox, let requestID = testRequestID else { return }
            resultsState.restartLoading()
            defer {
                if requestID != testRequestID {
                    resultsState.clear()
                }
            }
            do {
                let results = try await client.fetchPerformanceTestResults(
                    requestID: requestID, credential: credential)
                resultsState.finishLoading(results)
            } catch {
                resultsState.failLoading(with: .requestError(message: error.localizedDescription))
            }
        }
    }
}
