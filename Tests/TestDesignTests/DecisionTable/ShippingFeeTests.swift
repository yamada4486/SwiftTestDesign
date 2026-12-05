//
//  ShippingFeeTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import Foundation
import TestDesign
import Testing

struct ShippingFeeTests {
    @Test
    func membersAndOrdersAtOrAboveTheThresholdShipFree() {
        let columns = RuleColumns {
            RuleColumn("Member", values: [true, false])
            RuleColumn("Subtotal of at least $30", yes: 30 as Decimal, no: 29.99)
        }
        let rows: [RuleRow<Decimal, Bool, Bool>] = [
            .init(.value(true), .any, action: 0),
            .init(false, true, action: 0),
            .otherwise(5)
        ]
        let policy = ShippingPolicy(standardFeeInDollars: 5)
        let ruleTable = RuleTable(columns: columns, rows: rows, perform: policy.shippingFeeInDollars)

        #verifyRules(ruleTable)
    }
}

private struct ShippingPolicy {
    let standardFeeInDollars: Decimal

    func shippingFeeInDollars(isMember: Bool, subtotalInDollars: Decimal) -> Decimal {
        isMember || subtotalInDollars >= 30 ? 0 : standardFeeInDollars
    }
}
