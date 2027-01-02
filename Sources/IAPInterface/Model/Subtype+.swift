//
//  Subtype+.swift
//  InAppPurchaseViewer
//
//  Created by Go TAKAGI on 2025/03/08.
//

import AppStoreServerLibrary  // For Model

public typealias Subtype = AppStoreServerLibrary.Subtype

extension Subtype: @retroactive CaseIterable {
    public static var allCases: [Subtype] {
        [
            .accepted,
            .activeTokenReminder,
            .autoRenewDisabled,
            .autoRenewEnabled,
            .billingRecovery,
            .billingRetry,
            .bundlePlanChange,
            .created,
            .decreaseQuantity,
            .downgrade,
            .failure,
            .gracePeriod,
            .increaseQuantity,
            .initialBuy,
            .pending,
            .priceIncrease,
            .productNotForSale,
            .resubscribe,
            .seats,
            .summary,
            .upgrade,
            .unreported,
            .voluntary,
        ]
    }
}
