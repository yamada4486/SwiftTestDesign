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

private struct ParcelTable: RuleTable {
    typealias Fields = (RuleMatch<Bool>, Region)

    var columns: some RuleColumns {
        RuleColumn("Parcel weighs at least 750 g", yes: 750, no: 749).allowingWildcard()
        RuleColumn("Region", values: Region.allCases)
    }

    var rows: some RuleRows {
        RuleRow(true, .local, action: 100)
        RuleRow(.any, .local, action: 100)
    }

    func perform(_ input: (Int, Region)) -> Int {
        let _: Bool = input.0 // expected-error {{type 'Int' cannot be used as a boolean}}
        return input.0
    }

    @RuleTableRowBuilder<Self>
    var wildcardInExactColumn: some RuleRows {
        RuleRow(.any, .any, action: 100) // expected-error {{type 'Region' has no member 'any'}}
    }

    @RuleTableRowBuilder<Self>
    var tooManyEntries: some RuleRows {
        RuleRow(true, Region.local, false, action: 100) // expected-error {{pack expansion requires that 'Bool, Region, Bool' and 'RuleMatch<Bool>, Region' have the same shape}}
    }
}

private struct WildcardParcelTable: RuleTable {
    typealias Fields = (RuleMatch<Bool>, RuleMatch<Region>)

    var columns: some RuleColumns {
        RuleColumn("Parcel weighs at least 750 g", yes: 750, no: 749).allowingWildcard()
        RuleColumn("Region", values: Region.allCases).allowingWildcard()
    }

    var rows: some RuleRows {
        RuleRow(.any, .value(.local), action: 100)
        RuleRow(.any, .any, action: 100)
    }

    func perform(_ input: (Int, Region)) -> Int { input.0 }

    @RuleTableRowBuilder<Self>
    var wrongWildcardValue: some RuleRows {
        RuleRow(.any, .value(false), action: 100) // expected-error {{cannot convert value of type 'Bool' to expected argument type 'Region'}}
    }
}

private struct LiteralTable: RuleTable {
    typealias Fields = (RuleMatch<Double>, RuleMatch<Int>)

    var columns: some RuleColumns {
        RuleColumn("Weight (kg)", values: [0.5, 1.5]).allowingWildcard()
        RuleColumn("Count", values: [1, 2]).allowingWildcard()
    }

    var rows: some RuleRows { RuleRow(.any, 2, action: 0) }

    func perform(_ input: (Double, Int)) -> Int { input.1 }

    @RuleTableRowBuilder<Self>
    var stringInWeightColumn: some RuleRows {
        RuleRow("0.5", .any, action: 0) // expected-error {{generic enum 'RuleMatch' requires that 'Double' conform to 'ExpressibleByStringLiteral'}}
    }

    @RuleTableRowBuilder<Self>
    var fractionInCountColumn: some RuleRows {
        RuleRow(.any, 1.5, action: 0) // expected-error {{generic enum 'RuleMatch' requires that 'Int' conform to 'ExpressibleByFloatLiteral'}}
    }
}

private struct OrderedColumnsTable: RuleTable {
    var columns: some RuleColumns {
        RuleColumn("Size", values: Size.allCases)
        RuleColumn("Region", values: Region.allCases)
    }

    var rows: some RuleRows { RuleRow(.small, .local, action: 0) }

    func perform(_ input: (Size, Region)) -> Int { 0 }

    @RuleColumnBuilder<Self>
    var wrongColumnOrder: some RuleColumns { // expected-error 2 {{requires the types '(Size, Region)' and '(Region, Size)' be equivalent}}
        RuleColumn("Region", values: Region.allCases)
        RuleColumn("Size", values: Size.allCases)
    }

    @RuleTableRowBuilder<Self>
    var reversedCells: some RuleRows {
        RuleRow(.local, .small, action: 0) // expected-error {{type 'Size' has no member 'local'}} expected-error {{type 'Region' has no member 'small'}}
    }

    @RuleTableRowBuilder<Self>
    var missingCell: some RuleRows {
        let oneColumn = RuleRow(Size.small, action: 0)
        oneColumn // expected-error {{pack expansion requires that 'Size' and 'Size, Region' have the same shape}}
    }

    @RuleTableRowBuilder<Self>
    var missingCellInArray: some RuleRows {
        let oneColumn = RuleRow(Size.small, action: 0)
        [oneColumn] // expected-error {{cannot convert value of type 'RuleRow<Int, Size>' to expected element type}} expected-note {{arguments to generic parameter 'Value'}}
    }
}
