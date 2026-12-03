//
//  VideoRentalTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign
import Testing

struct VideoRentalTests {
    @Test
    func titleAgeRentalDayAndCustomerAgeDetermineTheDiscount() throws {
        try verifyRules(
            Column("Customer age", values: [18, 19, 64, 65]),
            Column("Available to rent for at least six months", yes: 6, no: 5),
            Column("Day of month", values: [1, 2])
        ) {
            Rule(.any, true, .any, action: 50)
            Rule(65, false, 1, action: 30)
            Rule(18, false, 2, action: 10)
            for age in [19, 64] {
                Rule(age, false, 2, action: 0)
            }
            Otherwise(20)
        } perform: { age, months, day in
            Self.discountPercent(age: age, monthsSinceRentalStart: months, dayOfMonth: day)
        } expect: { actual, expected in
            #expect(actual == expected)
        }
    }
}

private extension VideoRentalTests {
    static func discountPercent(age: Int, monthsSinceRentalStart: Int, dayOfMonth: Int) -> Int {
        if monthsSinceRentalStart >= 6 {
            return 50
        }
        if dayOfMonth == 1 {
            return age >= 65 ? 30 : 20
        }
        if age >= 65 {
            return 20
        }
        return age <= 18 ? 10 : 0
    }
}
