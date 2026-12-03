//
//  RollerCoasterTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign
import Testing

struct RollerCoasterTests {
    @Test
    func onlyEligibleRidersCanBoard() throws {
        try verifyRules(
            Column("Height at least 130 cm", yes: 130, no: 129),
            Column("Age 8 or older", yes: 8, no: 7),
            Column("Has a heart condition", values: [true, false])
        ) {
            Rule(true, true, false, action: .permitBoarding)
            Otherwise(.denyBoarding)
        } perform: { height, age, hasHeartCondition in
            Rider(heightInCentimeters: height, age: age, hasHeartCondition: hasHeartCondition).admission
        } expect: { actual, expected in
            #expect(actual == expected)
        }
    }
}

private extension RollerCoasterTests {
    enum Admission {
        case permitBoarding
        case denyBoarding
    }

    struct Rider {
        let heightInCentimeters: Int
        let age: Int
        let hasHeartCondition: Bool

        var admission: Admission {
            guard heightInCentimeters >= 130, age >= 8, !hasHeartCondition else { return .denyBoarding }
            return .permitBoarding
        }
    }
}
