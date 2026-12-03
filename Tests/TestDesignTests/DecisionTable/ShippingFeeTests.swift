import Foundation
import TestDesign
import Testing

struct ShippingFeeTests {
    @Test
    func membersAndOrdersAtOrAboveTheThresholdShipFree() throws {
        try verifyRules(
            Column("Member", values: [true, false]),
            Column("Subtotal of at least $30", yes: 30, no: 29.99)
        ) {
            Rule(true, .any, action: 0)
            Rule(false, true, action: 0)
            Otherwise(5)
        } perform: { isMember, subtotalInDollars in
            shippingFeeInDollars(isMember: isMember, subtotalInDollars: subtotalInDollars)
        } expect: { actual, expected in
            #expect(actual == expected)
        }
    }
}

private func shippingFeeInDollars(isMember: Bool, subtotalInDollars: Decimal) -> Decimal {
    isMember || subtotalInDollars >= 30 ? 0 : 5
}
