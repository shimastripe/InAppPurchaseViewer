//
//  NotificationHistoryItem+.swift
//
//
//  Created by shimastripe on 2024/02/11.
//

import SwiftUI

extension NotificationHistoryItem {

    public var eventIcon: String {
        switch (notificationType, subType) {
        case (.subscribed, .initialBuy):
            return "play.fill"
        case (.subscribed, .resubscribe):
            return "memories"
        case (.subscribed, .bundlePlanChange):
            return "shippingbox.fill"
        case (.offerRedeemed, _):
            return "gift"
        case (.didRenew, nil), (.didChangeRenewalPref, .upgrade), (.renewalExtended, _),
            (.renewalExtension, _), (.priceIncrease, .accepted), (.migration, _), (.priceChange, _):
            return "arrow.triangle.2.circlepath"
        case (.didChangeRenewalPref, .increaseQuantity):
            if #available(macOS 15.0, *) {
                return "person.2.badge.plus.fill"
            }
            return "person.crop.circle.badge.plus"
        case (.didChangeRenewalPref, .decreaseQuantity):
            if #available(macOS 15.0, *) {
                return "person.2.badge.minus.fill"
            }
            return "person.crop.circle.badge.minus"
        case (.unclaimSeats, _):
            return "person.crop.circle.badge.minus"
        case (.didChangeRenewalPref, .downgrade), (.didChangeRenewalPref, nil),
            (.didChangeRenewalStatus, nil), (.didChangeRenewalStatus, .autoRenewEnabled),
            (.didChangeRenewalStatus, .autoRenewDisabled),
            (.didChangeRenewalStatus, .bundlePlanChange):
            return "shuffle"
        case (.metadataUpdate, _):
            if #available(macOS 15.4, *) {
                return "long.text.page.and.pencil.fill"
            }
            return "pencil"
        case (.didFailToRenew, .gracePeriod):
            return "clock.badge.exclamationmark"
        case (.gracePeriodExpired, nil), (.didFailToRenew, nil):
            return "clock.badge.xmark"
        case (.didRenew, .billingRecovery):
            return "clock.badge.checkmark"
        case (.priceIncrease, .pending):
            return "signature"
        case (.revoke, _), (.expired, .voluntary), (.expired, .priceIncrease),
            (.expired, .billingRetry), (.expired, .productNotForSale),
            (.expired, .bundlePlanChange):
            return "slash.circle"
        case (.consumptionRequest, _):
            return "person.fill.questionmark"
        case (.refund, _):
            return "dollarsign.arrow.circlepath"
        case (.refundDeclined, _):
            return "exclamationmark.arrow.circlepath"
        case (.refundReversed, _):
            return "exclamationmark.arrow.triangle.2.circlepath"
        case (.externalPurchaseToken, .unreported), (.externalPurchaseToken, .activeTokenReminder),
            (.externalPurchaseToken, .created):
            return "creditcard.fill"
        case (.oneTimeCharge, _):
            return "cart.circle.fill"
        case (.rescindConsent, _):
            return "person.crop.circle.badge.xmark"
        case (.test, _):
            return "hammer"
        default:
            assertionFailure("Unexpected")
            return "questionmark"
        }
    }

    public var eventColor: Color {
        switch (notificationType, subType) {
        case (.subscribed, _), (.offerRedeemed, _), (.didRenew, _), (.renewalExtended, _),
            (.renewalExtension, .summary), (.didChangeRenewalPref, .upgrade), (.refundReversed, _),
            (.didChangeRenewalPref, .increaseQuantity), (.oneTimeCharge, _):
            return .green
        case (.didFailToRenew, .gracePeriod), (.metadataUpdate, _), (.migration, _):
            return .blue
        case (.didChangeRenewalPref, .downgrade), (.didChangeRenewalPref, nil),
            (.didChangeRenewalPref, .decreaseQuantity), (.didChangeRenewalStatus, _),
            (.didFailToRenew, _), (.gracePeriodExpired, _):
            return .yellow
        case (.expired, _), (.revoke, _), (.renewalExtension, .failure), (.refundDeclined, _),
            (.unclaimSeats, _):
            return .red
        case (.priceIncrease, _), (.priceChange, _):
            return .purple
        case (.consumptionRequest, _), (.refund, _):
            return .mint
        case (.externalPurchaseToken, .unreported), (.externalPurchaseToken, .activeTokenReminder),
            (.externalPurchaseToken, .created):
            return .indigo
        case (.rescindConsent, _):
            return .orange
        case (.test, _):
            return .cyan
        default:
            assertionFailure("Unexpected")
            return .black
        }
    }
}
