//
//  DecisionTableWidth.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign

private func checkDecisionTableWidth() {
    let positive = DecisionCondition<Int, Bool>("Positive") { $0 > 0 }
    let even = DecisionCondition<Int, Bool>("Even", isSatisfiedBy: { $0.isMultiple(of: 2) })
    _ = DecisionTable(
        conditions: [positive, even],
        rules: [.init(conditionValues: [positive.any, even.any], action: true)]
    )

    _ = DecisionTable(
        conditions: [positive, even],
        rules: [.init(conditionValues: [positive.any], action: true)] // expected-error {{expected '2' elements in inline array literal, but got '1'}}
    )
    _ = DecisionTable(
        conditions: [positive],
        rules: [.init(conditionValues: [positive.any, even.any], action: true)] // expected-error {{expected '1' elements in inline array literal, but got '2'}}
    )

    let pair = DecisionRule(conditionValues: [positive.any, even.any], action: true)
    _ = DecisionTable(conditions: [positive], rules: [pair]) // expected-error {{expected '2' elements in inline array literal, but got '1'}}
}

private enum Size: CaseIterable { case small }
private enum Region: CaseIterable { case local }

private struct Shipment: Hashable {
    let size: Size
    let region: Region
}

private func checkDecisionTableColumnTypes() {
    let size = Condition("Size", \Shipment.size)
    let region = Condition("Region", \Shipment.region)
    _ = DecisionTable(size, region) { Rule(.small, .local, action: 100) }

    _ = DecisionTable(size, region) { Rule(.local, .small, action: 100) } // expected-error {{reference to member 'local' cannot be resolved without a contextual type}} expected-error {{reference to member 'small' cannot be resolved without a contextual type}}
    let oneColumn = Rule(Size.small, action: 100)
    _ = DecisionTable(size, region) { oneColumn } // expected-error {{pack expansion requires that 'Size' and 'Size, Region' have the same shape}}
}

private func checkVerificationArgumentTypes() throws {
    let heavyParcel = Column("Parcel weighs at least 750 g", yes: 750, no: 749)
    let region = Column("Region", values: Region.allCases)
    let perform: (Int, Region) -> Int = { grams, _ in grams }
    let expect: (Int, Int) -> Void = { _, _ in }

    try verifyRules(heavyParcel, region, rules: { Rule(true, .local, action: 100) }, perform: perform, expect: expect)

    try verifyRules(heavyParcel, region, rules: { Rule(true, .any, action: 100) }, perform: perform, expect: expect)
    try verifyRules(heavyParcel, region, rules: { Rule(.any, .value(.local), action: 100) }, perform: perform, expect: expect)
    try verifyRules(heavyParcel, region, rules: { Rule(matching: .any, .any, action: 100) }, perform: perform, expect: expect)

    let threeColumns: Rule<Int, Bool, Region, Bool> = Rule(.any, .value(.local), .any, action: 100)
    try verifyRules(heavyParcel, region, rules: { threeColumns }, perform: perform, expect: expect) // expected-error {{pack expansion requires that}}
    try verifyRules(heavyParcel, region, rules: { Rule(.any, .value(false), action: 100) }, perform: perform, expect: expect) // expected-error {{cannot convert value of type 'Bool' to expected argument type 'Region'}}

    // expected-error@+2 {{type 'DecisionMatch<Bool>' has no member 'local'}}
    // expected-error@+1 {{generic enum 'DecisionMatch' requires the types 'Region' and 'Bool' be equivalent}}
    try verifyRules(heavyParcel, region, rules: { Rule(.local, true, action: 100) }, perform: perform, expect: expect)
    try verifyRules(heavyParcel, region) {
        for isHeavy in [true, false] {
            let oneColumn = Rule(isHeavy, action: 100)
            oneColumn // expected-error {{pack expansion requires that 'Bool' and 'Bool, Region' have the same shape}}
        }
    } perform: { grams, _ in grams } expect: { (_: Int, _: Int) in }

    try verifyRules(heavyParcel, region) {
        Otherwise(0)
    } perform: { grams, _ in
        let _: Bool = grams // expected-error {{type 'Int' cannot be used as a boolean}}
        return grams
    } expect: { (_: Int, _: Int) in }
}

private func checkLiteralColumnTypes() throws {
    let weight = Column("Weight (kg)", values: [0.5, 1.5])
    let count = Column("Count", values: [1, 2])
    let perform: (Double, Int) -> Int = { _, count in count }
    let expect: (Int, Int) -> Void = { _, _ in }

    // expected-error@+1 {{cannot convert value of type 'String' to expected argument type 'DecisionMatch<Double>'}}
    try verifyRules(weight, count, rules: { Rule("0.5", .any, action: 0) }, perform: perform, expect: expect)
    // expected-error@+1 {{cannot convert value of type 'Double' to expected argument type 'DecisionMatch<Int>'}}
    try verifyRules(weight, count, rules: { Rule(.any, 1.5, action: 0) }, perform: perform, expect: expect)
}
