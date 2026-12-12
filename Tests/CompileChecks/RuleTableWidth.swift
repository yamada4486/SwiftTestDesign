//
//  RuleTableWidth.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign

private enum Size: CaseIterable { case small }
private enum Region: CaseIterable { case local }

private func checkRowsRequireAnExplicitMatchingMode() {
    _ = RuleRow(1, action: 5) // expected-error {{missing argument label 'values:' in call}}
    _ = RuleColumn("Count", values: [1]).allowingWildcard() // expected-error {{has no member 'allowingWildcard'}}
}

private struct ParcelTable: RuleTable {
    typealias Fields = (Bool, Region)

    var columns: some RuleColumns {
        RuleColumn("Parcel weighs at least 750 g", yes: 750, no: 749)
        RuleColumn("Region", values: Region.allCases)
    }

    var rows: some RuleRows {
        RuleRow(values: true, .local, action: 100)
        RuleRow(valuesMatching: false, RuleMatch.any, action: 50)
    }

    func perform(_ input: (Int, Region)) -> Int {
        let _: Bool = input.0 // expected-error {{type 'Int' cannot be used as a boolean}}
        return input.0
    }

    @RuleTableRowBuilder<Self>
    var wildcardInExactRow: some RuleRows {
        RuleRow(values: true, .any, action: 100) // expected-error {{type 'Region' has no member 'any'}}
    }

    @RuleTableRowBuilder<Self>
    var tooManyEntries: some RuleRows {
        RuleRow(values: true, Region.local, false, action: 100) // expected-error {{pack expansion requires that 'Bool, Region, Bool' and 'Bool, Region' have the same shape}}
    }

    @RuleTableRowBuilder<Self>
    var wrongMatchValue: some RuleRows {
        RuleRow(valuesMatching: .any, .value(false), action: 100) // expected-error {{cannot convert value of type 'Bool' to expected argument type 'Region'}}
    }
}

private struct LiteralTable: RuleTable {
    var columns: some RuleColumns {
        RuleColumn("Weight (kg)", values: [0.5, 1.5])
        RuleColumn("Count", values: [1, 2])
    }

    var rows: some RuleRows { RuleRow(valuesMatching: RuleMatch.any, 2, action: 0) }

    func perform(_ input: (Double, Int)) -> Int { input.1 }

    @RuleTableRowBuilder<Self>
    var stringInWeightColumn: some RuleRows {
        RuleRow(values: "0.5", 1, action: 0) // expected-error {{cannot convert value of type 'String' to expected argument type 'Double'}}
    }

    @RuleTableRowBuilder<Self>
    var fractionInCountColumn: some RuleRows {
        RuleRow(valuesMatching: RuleMatch.any, 1.5, action: 0) // expected-error {{generic enum 'RuleMatch' requires that 'Int' conform to 'ExpressibleByFloatLiteral'}}
    }
}

private struct OrderedColumnsTable: RuleTable {
    var columns: some RuleColumns {
        RuleColumn("Size", values: Size.allCases)
        RuleColumn("Region", values: Region.allCases)
    }

    var rows: some RuleRows { RuleRow(values: .small, .local, action: 0) }

    func perform(_ input: (Size, Region)) -> Int { 0 }

    @RuleColumnBuilder<Self>
    var wrongColumnOrder: some RuleColumns { // expected-error 2 {{requires the types '(Size, Region)' and '(Region, Size)' be equivalent}}
        RuleColumn("Region", values: Region.allCases)
        RuleColumn("Size", values: Size.allCases)
    }

    @RuleTableRowBuilder<Self>
    var reversedCells: some RuleRows {
        RuleRow(values: .local, .small, action: 0) // expected-error {{type 'Size' has no member 'local'}} expected-error {{type 'Region' has no member 'small'}}
    }

    @RuleTableRowBuilder<Self>
    var missingCell: some RuleRows {
        let oneColumn = RuleRow(values: Size.small, action: 0)
        oneColumn // expected-error {{pack expansion requires that 'Size' and 'Size, Region' have the same shape}}
    }

    @RuleTableRowBuilder<Self>
    var missingCellInArray: some RuleRows {
        let oneColumn = RuleRow(valuesMatching: RuleMatch<Size>.any, action: 0)
        [oneColumn] // expected-error {{pack expansion requires that 'Size' and 'Size, Region' have the same shape}}
    }

    @RuleTableRowBuilder<Self>
    var inferredRuleArrays: some RuleRows {
        []
        [.otherwise(0)]
    }
}
