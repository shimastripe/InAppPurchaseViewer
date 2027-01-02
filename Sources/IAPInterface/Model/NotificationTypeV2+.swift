//
//  NotificationTypeV2+.swift
//  InAppPurchaseViewer
//
//  Created by Go TAKAGI on 2025/03/08.
//

import AppStoreServerLibrary  // For Model

public typealias NotificationTypeV2 = AppStoreServerLibrary.NotificationTypeV2

extension NotificationTypeV2: @retroactive CaseIterable {
    public static var allCases: [NotificationTypeV2] {
        [
            .consumptionRequest,
            .didChangeRenewalPref,
            .didChangeRenewalStatus,
            .didFailToRenew,
            .didRenew,
            .expired,
            .externalPurchaseToken,
            .gracePeriodExpired,
            .metadataUpdate,
            .migration,
            .offerRedeemed,
            .oneTimeCharge,
            .priceChange,
            .priceIncrease,
            .refund,
            .refundDeclined,
            .refundReversed,
            .renewalExtended,
            .renewalExtension,
            .rescindConsent,
            .revoke,
            .subscribed,
            .test,
            .unclaimSeats,
        ]
    }
}
