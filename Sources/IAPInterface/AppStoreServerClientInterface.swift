//
//  AppStoreServerClientInterface.swift
//
//
//  Created by shimastripe on 2024/02/07.
//

import Dependencies
import DependenciesMacros
import Foundation

import enum AppStoreServerLibrary.OfferDiscountType

@DependencyClient
public struct AppStoreServerClient: Sendable {

    public enum AppStoreServerClientError: LocalizedError {
        case requestError(
            statusCode: Int?, rawApiError: Int64?, errorMessage: String?, causedBy: (any Error)?)
        case unknownAPIError(message: String?)

        public var errorDescription: String? {
            switch self {
            case .requestError(let statusCode, let rawApiError, let errorMessage, let causedBy):
                "request error: statusCode: \(statusCode.map(\.description) ?? "nil"), rawApiError: \(rawApiError.map(\.description) ?? "nil"), errorMessage: \(errorMessage ?? "nil"), causedBy: \(causedBy?.localizedDescription ?? "nil")"
            case .unknownAPIError(let message):
                message
            }
        }
    }

    public var fetchNotificationHistory:
        @Sendable (
            _ request: NotificationHistoryRequest,
            _ paginationToken: String?,
            _ credential: IAPEnvironment, _ rootCertificate: Data, _ environment: ServerEnvironment
        )
            async throws -> NotificationHistoryModel

    public var fetchTransactionHistory:
        @Sendable (
            _ startDate: Date, _ endDate: Date, _ transactionID: String,
            _ revision: String?, _ credential: IAPEnvironment, _ rootCertificate: Data,
            _ environment: ServerEnvironment
        ) async throws -> TransactionHistory

    public var fetchAllSubscriptionStatuses:
        @Sendable (
            _ transactionID: String, _ credential: IAPEnvironment, _ rootCertificate: Data,
            _ environment: ServerEnvironment
        ) async throws -> SubscriptionStatus

    public var fetchTransactionInfo:
        @Sendable (
            _ transactionID: String, _ credential: IAPEnvironment, _ rootCertificate: Data,
            _ environment: ServerEnvironment
        ) async throws -> JWSTransactionDecodedPayload
}

// MARK: Implementation
extension AppStoreServerClient: TestDependencyKey {
    public static let testValue = Self()
    public static let previewValue: AppStoreServerClient = {
        let makeDate:
            @Sendable (_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date? =
                {
                    (year, month, day, hour, minute) in
                    Calendar.current.date(
                        from: .init(
                            year: year, month: month, day: day, hour: hour, minute: minute))
                }

        @Sendable func makeTransaction(
            originalTransactionId: String, transactionId: String,
            subscriptionGroupIdentifier: String? = nil,
            purchaseDate: Date?, originalPurchaseDate: Date?, expiresDate: Date?,
            transactionReason: TransactionReason? = nil, price: Int64,
            offerType: OfferType? = nil, offerDiscountType: OfferDiscountType? = nil
        ) throws -> JWSTransactionDecodedPayload {
            try .init(
                currency: "JPY",
                environment: .sandbox,
                expiresDate: expiresDate,
                offerDiscountType: offerDiscountType,
                offerType: offerType,
                originalPurchaseDate: originalPurchaseDate,
                originalTransactionId: originalTransactionId,
                price: price,
                purchaseDate: purchaseDate,
                subscriptionGroupIdentifier: subscriptionGroupIdentifier,
                transactionId: transactionId,
                transactionReason: transactionReason
            )
        }

        return .init(
            fetchNotificationHistory: { _, _, _, _, _ in
                NotificationHistoryModel(
                    paginationToken: "paginationToken", hasMore: true,
                    items: [
                        .init(
                            .init(
                                notificationType: .subscribed, subtype: .initialBuy,
                                signedDate: makeDate(2024, 4, 1, 9, 0), notificationUUID: "1"),
                            transactionInfo: try makeTransaction(
                                originalTransactionId: "1000000000000000",
                                transactionId: "1000000000000000",
                                purchaseDate: makeDate(2024, 4, 1, 9, 0),
                                originalPurchaseDate: makeDate(2024, 4, 1, 9, 0),
                                expiresDate: makeDate(2024, 5, 1, 9, 0),
                                price: 0), renewalInfo: nil)!,
                        .init(
                            .init(
                                notificationType: .didRenew,
                                signedDate: makeDate(2024, 5, 1, 9, 0), notificationUUID: "2"),
                            transactionInfo: try makeTransaction(
                                originalTransactionId: "1000000000000000",
                                transactionId: "1000000000000001",
                                purchaseDate: makeDate(2024, 5, 1, 9, 0),
                                originalPurchaseDate: makeDate(2024, 4, 1, 9, 0),
                                expiresDate: makeDate(2024, 6, 1, 9, 0),
                                price: 500000), renewalInfo: nil)!,
                        .init(
                            .init(
                                notificationType: .didFailToRenew, subtype: .gracePeriod,
                                signedDate: makeDate(2024, 6, 1, 9, 0), notificationUUID: "3"),
                            transactionInfo: try makeTransaction(
                                originalTransactionId: "1000000000000000",
                                transactionId: "1000000000000001",
                                purchaseDate: makeDate(2024, 5, 1, 9, 0),
                                originalPurchaseDate: makeDate(2024, 4, 1, 9, 0),
                                expiresDate: makeDate(2024, 6, 1, 9, 0),
                                price: 500000), renewalInfo: nil)!,
                        .init(
                            .init(
                                notificationType: .gracePeriodExpired,
                                signedDate: makeDate(2024, 6, 17, 9, 0), notificationUUID: "4"),
                            transactionInfo: try makeTransaction(
                                originalTransactionId: "1000000000000000",
                                transactionId: "1000000000000001",
                                purchaseDate: makeDate(2024, 5, 1, 9, 0),
                                originalPurchaseDate: makeDate(2024, 4, 1, 9, 0),
                                expiresDate: makeDate(2024, 6, 1, 9, 0),
                                price: 500000), renewalInfo: nil)!,
                        .init(
                            .init(
                                notificationType: .expired, subtype: .billingRetry,
                                signedDate: makeDate(2024, 7, 1, 9, 0), notificationUUID: "5"),
                            transactionInfo: try makeTransaction(
                                originalTransactionId: "1000000000000000",
                                transactionId: "1000000000000001",
                                purchaseDate: makeDate(2024, 5, 1, 9, 0),
                                originalPurchaseDate: makeDate(2024, 4, 1, 9, 0),
                                expiresDate: makeDate(2024, 6, 1, 9, 0),
                                price: 500000), renewalInfo: nil)!,
                        .init(
                            .init(
                                notificationType: .subscribed, subtype: .initialBuy,
                                signedDate: makeDate(2024, 8, 1, 9, 0), notificationUUID: "6"),
                            transactionInfo: try makeTransaction(
                                originalTransactionId: "2000000000000000",
                                transactionId: "2000000000000000",
                                purchaseDate: makeDate(2024, 8, 1, 9, 0),
                                originalPurchaseDate: makeDate(2024, 8, 1, 9, 0),
                                expiresDate: makeDate(2024, 9, 1, 9, 0),
                                price: 0), renewalInfo: nil)!,
                        .init(
                            .init(
                                notificationType: .didRenew,
                                signedDate: makeDate(2024, 9, 1, 9, 0), notificationUUID: "7"),
                            transactionInfo: try makeTransaction(
                                originalTransactionId: "2000000000000000",
                                transactionId: "2000000000000001",
                                purchaseDate: makeDate(2024, 9, 1, 9, 0),
                                originalPurchaseDate: makeDate(2024, 8, 1, 9, 0),
                                expiresDate: makeDate(2024, 10, 1, 9, 0),
                                price: 500000), renewalInfo: nil)!,
                        .init(
                            .init(
                                notificationType: .subscribed, subtype: .resubscribe,
                                signedDate: makeDate(2024, 9, 1, 15, 0), notificationUUID: "8"),
                            transactionInfo: try makeTransaction(
                                originalTransactionId: "1000000000000000",
                                transactionId: "1000000000000002",
                                purchaseDate: makeDate(2024, 9, 1, 15, 0),
                                originalPurchaseDate: makeDate(2024, 9, 1, 15, 0),
                                expiresDate: makeDate(2024, 10, 1, 15, 0),
                                price: 500000), renewalInfo: nil)!,
                        .init(
                            .init(
                                notificationType: .didRenew,
                                signedDate: makeDate(2024, 10, 1, 9, 0), notificationUUID: "9"),
                            transactionInfo: try makeTransaction(
                                originalTransactionId: "2000000000000000",
                                transactionId: "2000000000000001",
                                purchaseDate: makeDate(2024, 10, 1, 9, 0),
                                originalPurchaseDate: makeDate(2024, 8, 1, 9, 0),
                                expiresDate: makeDate(2024, 11, 1, 9, 0),
                                price: 500000), renewalInfo: nil)!,
                        .init(
                            .init(
                                notificationType: .didRenew,
                                signedDate: makeDate(2024, 10, 1, 15, 0), notificationUUID: "10"),
                            transactionInfo: try makeTransaction(
                                originalTransactionId: "1000000000000000",
                                transactionId: "1000000000000003",
                                purchaseDate: makeDate(2024, 10, 1, 15, 0),
                                originalPurchaseDate: makeDate(2024, 9, 1, 15, 0),
                                expiresDate: makeDate(2024, 11, 1, 15, 0),
                                price: 500000), renewalInfo: nil)!,
                    ])
            },
            fetchTransactionHistory: { _, _, _, _, _, _, _ in
                TransactionHistory(
                    revision: "revision", hasMore: true, bundleId: nil, appAppleId: nil,
                    environment: .sandbox,
                    items: [
                        try makeTransaction(
                            originalTransactionId: "1000000000000000",
                            transactionId: "1000000000000000",
                            purchaseDate: makeDate(2024, 4, 1, 9, 0),
                            originalPurchaseDate: makeDate(2024, 4, 1, 9, 0),
                            expiresDate: makeDate(2024, 5, 1, 9, 0),
                            transactionReason: .purchase,
                            price: 0,
                            offerType: .introductoryOffer,
                            offerDiscountType: .freeTrial),
                        try makeTransaction(
                            originalTransactionId: "1000000000000000",
                            transactionId: "1000000000000001",
                            purchaseDate: makeDate(2024, 5, 1, 9, 0),
                            originalPurchaseDate: makeDate(2024, 5, 1, 9, 0),
                            expiresDate: makeDate(2024, 6, 1, 9, 0),
                            transactionReason: .renewal,
                            price: 500000),
                        try makeTransaction(
                            originalTransactionId: "1000000000000000",
                            transactionId: "1000000000000002",
                            purchaseDate: makeDate(2024, 6, 1, 9, 0),
                            originalPurchaseDate: makeDate(2024, 6, 1, 9, 0),
                            expiresDate: makeDate(2024, 7, 1, 9, 0),
                            transactionReason: .renewal,
                            price: 500000),
                        try makeTransaction(
                            originalTransactionId: "1000000000000000",
                            transactionId: "1000000000000003",
                            purchaseDate: makeDate(2024, 7, 1, 9, 0),
                            originalPurchaseDate: makeDate(2024, 7, 1, 9, 0),
                            expiresDate: makeDate(2024, 8, 1, 9, 0),
                            transactionReason: .renewal,
                            price: 500000),
                        try makeTransaction(
                            originalTransactionId: "1000000000000000",
                            transactionId: "1000000000000004",
                            purchaseDate: makeDate(2024, 10, 1, 15, 0),
                            originalPurchaseDate: makeDate(2024, 10, 1, 15, 0),
                            expiresDate: makeDate(2024, 11, 1, 15, 0),
                            transactionReason: .purchase,
                            price: 500000),
                        try makeTransaction(
                            originalTransactionId: "1000000000000000",
                            transactionId: "1000000000000005",
                            purchaseDate: makeDate(2024, 12, 1, 9, 0),
                            originalPurchaseDate: makeDate(2024, 12, 1, 9, 0),
                            expiresDate: makeDate(2025, 1, 1, 9, 0),
                            transactionReason: .purchase,
                            price: 500000),
                    ])
            },
            fetchAllSubscriptionStatuses: { _, _, _, _ in
                SubscriptionStatus(
                    environment: .sandbox, bundleID: nil, appAppleID: nil,
                    items: [
                        .init(
                            subscriptionGroupIdentifier: "11111111",
                            items: [
                                .init(
                                    status: .active, originalTransactionId: "1000000000000000",
                                    transaction: try makeTransaction(
                                        originalTransactionId: "1000000000000000",
                                        transactionId: "1000000000000009",
                                        subscriptionGroupIdentifier: "1000000000000000",
                                        purchaseDate: makeDate(2024, 4, 1, 9, 0),
                                        originalPurchaseDate: makeDate(2024, 4, 1, 9, 0),
                                        expiresDate: makeDate(2024, 5, 1, 9, 0),
                                        price: 500000),
                                    renewalInfo: nil)
                            ]),
                        .init(
                            subscriptionGroupIdentifier: "22222222",
                            items: [
                                .init(
                                    status: .billingGracePeriod,
                                    originalTransactionId: "2000000000000000",
                                    transaction: try makeTransaction(
                                        originalTransactionId: "2000000000000000",
                                        transactionId: "2000000000000004",
                                        subscriptionGroupIdentifier: "2000000000000000",
                                        purchaseDate: makeDate(2024, 7, 1, 9, 0),
                                        originalPurchaseDate: makeDate(2024, 7, 1, 9, 0),
                                        expiresDate: makeDate(2024, 7, 15, 9, 0),
                                        price: 980000),
                                    renewalInfo: nil)
                            ]),
                        .init(
                            subscriptionGroupIdentifier: "33333333",
                            items: [
                                .init(
                                    status: .expired, originalTransactionId: "3000000000000000",
                                    transaction: try makeTransaction(
                                        originalTransactionId: "3000000000000000",
                                        transactionId: "3000000000000010",
                                        subscriptionGroupIdentifier: "3000000000000000",
                                        purchaseDate: makeDate(2024, 5, 1, 9, 0),
                                        originalPurchaseDate: makeDate(2024, 5, 1, 9, 0),
                                        expiresDate: makeDate(2024, 6, 1, 9, 0),
                                        price: 700000),
                                    renewalInfo: nil)
                            ]),
                    ])
            },
            fetchTransactionInfo: { _, _, _, _ in
                try makeTransaction(
                    originalTransactionId: "1000000000000000",
                    transactionId: "1000000000000005",
                    purchaseDate: makeDate(2024, 12, 1, 9, 0),
                    originalPurchaseDate: makeDate(2024, 4, 1, 9, 0),
                    expiresDate: makeDate(2025, 1, 1, 9, 0),
                    transactionReason: .renewal,
                    price: 500000)
            })
    }()
}
