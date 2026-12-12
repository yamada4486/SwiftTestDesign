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
    private let policy = ShippingPolicy()

    @Test
    func domesticStandardMemberBelowThresholdShipsFree() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .standard, isMember: true, subtotalInDollars: 29.99
        ) == 0)
    }

    @Test
    func domesticStandardMemberAtThresholdShipsFree() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .standard, isMember: true, subtotalInDollars: 30
        ) == 0)
    }

    @Test
    func domesticStandardNonmemberBelowThresholdPaysFiveDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .standard, isMember: false, subtotalInDollars: 29.99
        ) == 5)
    }

    @Test
    func domesticStandardNonmemberAtThresholdShipsFree() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .standard, isMember: false, subtotalInDollars: 30
        ) == 0)
    }

    @Test
    func domesticExpressMemberBelowThresholdPaysTenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .express, isMember: true, subtotalInDollars: 29.99
        ) == 10)
    }

    @Test
    func domesticExpressMemberAtThresholdPaysTenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .express, isMember: true, subtotalInDollars: 30
        ) == 10)
    }

    @Test
    func domesticExpressNonmemberBelowThresholdPaysTenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .express, isMember: false, subtotalInDollars: 29.99
        ) == 10)
    }

    @Test
    func domesticExpressNonmemberAtThresholdPaysTenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .express, isMember: false, subtotalInDollars: 30
        ) == 10)
    }

    @Test
    func internationalStandardMemberBelowThresholdPaysFifteenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .standard, isMember: true, subtotalInDollars: 29.99
        ) == 15)
    }

    @Test
    func internationalStandardMemberAtThresholdPaysFifteenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .standard, isMember: true, subtotalInDollars: 30
        ) == 15)
    }

    @Test
    func internationalStandardNonmemberBelowThresholdPaysFifteenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .standard, isMember: false, subtotalInDollars: 29.99
        ) == 15)
    }

    @Test
    func internationalStandardNonmemberAtThresholdPaysFifteenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .standard, isMember: false, subtotalInDollars: 30
        ) == 15)
    }

    @Test
    func internationalExpressMemberBelowThresholdPaysTwentyFiveDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .express, isMember: true, subtotalInDollars: 29.99
        ) == 25)
    }

    @Test
    func internationalExpressMemberAtThresholdPaysTwentyFiveDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .express, isMember: true, subtotalInDollars: 30
        ) == 25)
    }

    @Test
    func internationalExpressNonmemberBelowThresholdPaysTwentyFiveDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .express, isMember: false, subtotalInDollars: 29.99
        ) == 25)
    }

    @Test
    func internationalExpressNonmemberAtThresholdPaysTwentyFiveDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .express, isMember: false, subtotalInDollars: 30
        ) == 25)
    }

    @Test
    func shippingFeesMatchAllSixteenCombinations() async {
        await #verifyRules(ShippingFeeTable(policy: policy))
    }
}

private struct ShippingFeeTable: RuleTable {
    typealias Fields = (Destination, Service, Bool, Bool)

    let policy: ShippingPolicy

    var columns: some RuleColumns {
        RuleColumn("Destination", values: Destination.allCases)
        RuleColumn("Service", values: Service.allCases)
        RuleColumn("Member", values: [true, false])
        RuleColumn("Subtotal of at least $30", yes: 30 as Decimal, no: 29.99)
    }

    var rows: some RuleRows {
        RuleRow(valuesMatching: .value(.domestic), .value(.standard), .value(true), .any, action: 0)
        RuleRow(values: .domestic, .standard, false, true, action: 0)
        RuleRow(values: .domestic, .standard, false, false, action: 5)
        RuleRow(valuesMatching: .value(.domestic), .value(.express), .any, .any, action: 10)
        RuleRow(valuesMatching: .value(.international), .value(.standard), .any, .any, action: 15)
        RuleRow(valuesMatching: .value(.international), .value(.express), .any, .any, action: 25)
    }

    func perform(_ inputs: (Destination, Service, Bool, Decimal)) -> Decimal {
        let (destination, service, isMember, subtotal) = inputs
        return policy.shippingFeeInDollars(
            destination: destination, service: service, isMember: isMember, subtotalInDollars: subtotal
        )
    }
}

private enum Destination: CaseIterable {
    case domestic, international
}

private enum Service: CaseIterable {
    case standard, express
}

private struct ShippingPolicy {
    func shippingFeeInDollars(
        destination: Destination, service: Service, isMember: Bool, subtotalInDollars: Decimal
    ) -> Decimal {
        switch (destination, service) {
        case (.domestic, .standard): isMember || subtotalInDollars >= 30 ? 0 : 5
        case (.domestic, .express): 10
        case (.international, .standard): 15
        case (.international, .express): 25
        }
    }
}
