import Foundation
import TestDesign
import Testing

struct ShippingFeeTests {
    @Test
    func membersAndOrdersAtOrAboveTheThresholdShipFree() {
        let ruleTable = RuleTable(
            columns: RuleColumns {
                RuleColumn("Member", values: [true, false])
                RuleColumn("Subtotal of at least $30", yes: 30 as Decimal, no: 29.99)
            },
            rows: [
                .init(.value(true), .any, action: 0),
                .init(false, true, action: 0),
                .otherwise(5)
            ]
        ) { isMember, subtotalInDollars in
            shippingFeeInDollars(isMember: isMember, subtotalInDollars: subtotalInDollars)
        }

        #verifyRules(ruleTable)
    }
}

private func shippingFeeInDollars(isMember: Bool, subtotalInDollars: Decimal) -> Decimal {
    isMember || subtotalInDollars >= 30 ? 0 : 5
}
