//
//  IAPViewTests.swift
//
//
//  Created by Go TAKAGI on 2024/03/03.
//

import Foundation
import IAPInterface
import Testing

@testable import IAPView

struct IAPViewTests {

    @Test
    func `Token creation date displays decoded milliseconds`() throws {
        let json = """
            {
                "notificationType": "EXTERNAL_PURCHASE_TOKEN",
                "subtype": "CREATED",
                "notificationUUID": "notification-id",
                "externalPurchaseToken": {
                    "externalPurchaseId": "purchase-id",
                    "tokenCreationDate": 1700000000000,
                    "appAppleId": 12345,
                    "bundleId": "com.example.app"
                }
            }
            """
        let payload = try JSONDecoder().decode(
            ResponseBodyV2DecodedPayload.self, from: Data(json.utf8))
        let item = try #require(
            NotificationHistoryItem(payload, transactionInfo: nil, renewalInfo: nil))

        #expect(
            NotificationColumnID.tokenCreationDate.value(from: item)
                == Date(timeIntervalSince1970: 1_700_000_000).formatted()
        )
    }
}
