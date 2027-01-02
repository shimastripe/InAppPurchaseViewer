//
//  IAPClientTests.swift
//
//
//  Created by Go TAKAGI on 2024/03/03.
//

import Foundation
import IAPInterface
import Testing

@testable import IAPClient

struct IAPClientTests {

    @Test
    @MainActor
    func `Preview client builds transaction payloads`() async throws {
        let client = AppStoreServerClient.previewValue
        let credential = IAPEnvironment(
            bundleID: "com.example.app", issuerID: "issuer-id", keyID: "key-id",
            appAppleID: 1_234_567_890, encodedKey: "private-key")
        let startDate = Date(timeIntervalSince1970: 0)
        let endDate = Date(timeIntervalSince1970: 60)
        let transactionID = "1000000000000005"

        let notifications = try await client.fetchNotificationHistory(
            request: .init(startDate: startDate, endDate: endDate), paginationToken: nil,
            credential: credential, rootCertificate: Data(), environment: .sandbox)
        let firstNotification = try #require(notifications.items.first)
        #expect(firstNotification.notificationType == .subscribed)
        #expect(firstNotification.signedDate == firstNotification.transactionInfo?.purchaseDate)

        let history = try await client.fetchTransactionHistory(
            startDate: startDate, endDate: endDate, transactionID: transactionID, revision: nil,
            credential: credential, rootCertificate: Data(), environment: .sandbox)
        #expect(history.items.first?.offerType == .introductoryOffer)
        #expect(history.items.first?.offerDiscountType == .freeTrial)

        let statuses = try await client.fetchAllSubscriptionStatuses(
            transactionID: transactionID, credential: credential, rootCertificate: Data(),
            environment: .sandbox)
        let subscription = try #require(statuses.items.first?.items.first)
        #expect(
            subscription.transaction?.originalTransactionId == subscription.originalTransactionId)

        let transaction = try await client.fetchTransactionInfo(
            transactionID: transactionID, credential: credential, rootCertificate: Data(),
            environment: .sandbox)
        #expect(transaction.transactionId == transactionID)
        #expect(transaction.transactionReason == .renewal)
        #expect(transaction.currency == "JPY")
    }
}
