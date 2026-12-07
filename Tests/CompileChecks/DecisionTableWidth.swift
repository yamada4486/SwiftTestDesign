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
    let size = DecisionCondition("Size", \Shipment.size)
    let region = DecisionCondition("Region", \Shipment.region)
    _ = DecisionTable(size, region) { RuleRow(.small, .local, action: 100) }
    _ = DecisionTable(size, region.allowingWildcard()) { RuleRow(.small, .any, action: 100) }

    _ = DecisionTable(size, region) { RuleRow(.local, .small, action: 100) } // expected-error {{type 'Size' has no member 'local'}} expected-error {{type 'Region' has no member 'small'}}
    let oneColumn = RuleRow(Size.small, action: 100)
    _ = DecisionTable(size, region) { oneColumn } // expected-error {{pack expansion requires that 'Size' and 'Size, Region' have the same shape}}
}

private func checkVerificationArgumentTypes() {
    let heavyParcel = RuleColumn("Parcel weighs at least 750 g", yes: 750, no: 749)
    let region = RuleColumn("Region", values: Region.allCases)
    let columns = RuleColumns(heavyParcel, region)
    let perform: (Int, Region) -> Int = { grams, _ in grams }

    _ = RuleTable(columns: columns, rows: [.init(true, .local, action: 100)], perform: perform)
    _ = RuleTable(columns: columns, rows: [.init(true, .any, action: 100)], perform: perform) // expected-error {{type 'Region' has no member 'any'}}

    let mixed = RuleColumns(heavyParcel.allowingWildcard(), region)
    _ = RuleTable(columns: mixed, rows: [.init(.any, .local, action: 100)], perform: perform)
    _ = RuleTable(columns: mixed, rows: { RuleRow(.any, .any, action: 100) }, perform: perform) // expected-error {{type 'Region' has no member 'any'}}
    let patterns = RuleColumns(heavyParcel.allowingWildcard(), region.allowingWildcard())
    _ = RuleTable(columns: patterns, rows: [.init(.any, .value(.local), action: 100)], perform: perform)
    _ = RuleTable(columns: patterns, rows: [.init(matching: .any, .any, action: 100)], perform: perform)
    _ = RuleTable(columns: patterns, rows: [.init(.any, .value(false), action: 100)], perform: perform) // expected-error {{cannot convert value of type 'Bool' to expected argument type 'Region'}}

    let threeColumns: RuleRow<Int, Bool, Region, Bool> = .init(true, .local, false, action: 100)
    _ = RuleTable(columns: columns, rows: [threeColumns], perform: perform) // expected-error {{cannot convert value of type 'RuleRow<Int, Bool, Region, Bool>' to expected element type}} expected-note {{arguments to generic parameter 'Value'}}

    _ = RuleTable(columns: columns, rows: [.otherwise(0)]) { grams, _ in
        let _: Bool = grams // expected-error {{type 'Int' cannot be used as a boolean}}
        return grams
    }
}

private func checkLiteralColumnTypes() {
    let columns = RuleColumns {
        RuleColumn("Weight (kg)", values: [0.5, 1.5]).allowingWildcard()
        RuleColumn("Count", values: [1, 2]).allowingWildcard()
    }
    let perform: (Double, Int) -> Int = { _, count in count }
    _ = RuleTable(columns: columns, rows: { RuleRow(.any, 2, action: 0) }, perform: perform)

    // expected-error@+1 {{generic enum 'RuleMatch' requires that 'Double' conform to 'ExpressibleByStringLiteral'}}
    _ = RuleTable(columns: columns, rows: [.init("0.5", .any, action: 0)], perform: perform)
    // expected-error@+1 {{generic enum 'RuleMatch' requires that 'Int' conform to 'ExpressibleByFloatLiteral'}}
    _ = RuleTable(columns: columns, rows: [.init(.any, 1.5, action: 0)], perform: perform)
}

private func checkColumnBuilderAndArrayRules() {
    let columns = RuleColumns {
        RuleColumn("Size", values: Size.allCases)
        RuleColumn("Region", values: Region.allCases)
    }
    let oneColumn: RuleRow<Int, Size> = .init(.small, action: 0)
    _ = RuleTable(columns: columns, rows: [oneColumn], perform: { _, _ in 0 }) // expected-error {{cannot convert value of type 'RuleRow<Int, Size>' to expected element type}} expected-note {{arguments to generic parameter 'Value'}}
    _ = RuleTable(columns: columns, rows: [.init(.small, .local, action: 0)], perform: { _, _ in 0 })

    let perform: (Size, Region) -> Int = { _, _ in 0 }
    _ = RuleTable(columns: columns, rows: { RuleRow(.small, .local, action: 0) }, perform: perform)
    _ = RuleTable(columns: columns, rows: { oneColumn }, perform: perform) // expected-error {{pack expansion requires that 'Size' and 'Size, Region' have the same shape}}
    _ = RuleTable(columns: columns, rows: { RuleRow(.local, .small, action: 0) }, perform: perform) // expected-error {{type 'Size' has no member 'local'}} expected-error {{type 'Region' has no member 'small'}}
}
