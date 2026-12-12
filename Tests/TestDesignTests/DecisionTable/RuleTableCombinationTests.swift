//
//  RuleTableCombinationTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign
import Testing

struct RuleTableCombinationTests {
    @Test
    @MainActor
    func verifiesFeasibleShipmentsInDeclarationOrder() async {
        @MainActor final class Shipments: RuleTable {
            var shipments: [Shipment] = []

            nonisolated var columns: some RuleColumns {
                RuleColumn("Priority", values: [true, false])
                RuleColumn("Destination", values: Destination.allCases)
            }

            nonisolated var rows: some RuleRows {
                RuleRow(values: true, .local, action: 100)
                RuleRow(values: true, .island, infeasibleBecause: "Priority delivery is unavailable for island destinations.")
                RuleRow(values: false, .island, action: 200)
                RuleRow.otherwise(0)
            }

            @MainActor
            func perform(_ input: (Bool, Destination)) async -> Int {
                let (priority, destination) = input
                await Task.yield()
                shipments.append(Shipment(isPriority: priority, destination: destination))
                if priority { return 100 }
                return destination == .island ? 200 : 0
            }
        }

        let table = Shipments()
        await #verifyRules(table)
        #expect(table.shipments == [
            Shipment(isPriority: true, destination: .local),
            Shipment(isPriority: false, destination: .island),
            Shipment(isPriority: false, destination: .local)
        ])
    }

    @Test
    func skipsEveryDestinationMatchedByAnInfeasibleRule() async {
        final class Shipments: RuleTable {
            var shipments: [Shipment] = []

            var columns: some RuleColumns {
                RuleColumn("Priority", values: [true, false])
                RuleColumn("Destination", values: Destination.allCases)
            }

            var rows: some RuleRows {
                RuleRow(valuesMatching: .value(true), .any, infeasibleBecause: "Priority delivery is suspended.")
                RuleRow(values: false, .island, action: 200)
                RuleRow.otherwise(0)
            }

            func perform(_ input: (Bool, Destination)) -> Int {
                let (priority, destination) = input
                shipments.append(Shipment(isPriority: priority, destination: destination))
                return destination == .island ? 200 : 0
            }
        }

        let table = Shipments()
        await #verifyRules(table)
        #expect(table.shipments == [
            Shipment(isPriority: false, destination: .island),
            Shipment(isPriority: false, destination: .local)
        ])
    }

    @Test
    func unresolvedRulesReportTheirNumberAndQuestionBeforeExecution() async {
        struct Counts: RuleTable {
            var columns: some RuleColumns { RuleColumn("Negative", values: [false, true]) }

            var rows: some RuleRows {
                RuleRow.otherwise("Accepted")
                RuleRow(values: true, unresolvedBecause: "Should a negative count be treated as a return?")
            }

            func perform(_ negative: Bool) -> String {
                Issue.record("An unresolved rule reached the operation.")
                return "Accepted"
            }
        }

        let failures = await verificationFailures { await #verifyRules(Counts()) }
        #expect(failures == ["Invalid decision table: Rule R2 is unresolved for (Negative=true). Should a negative count be treated as a return?"])
    }

    @Test
    func unresolvedWildcardReportsTheFirstMatchingCombinationBeforeExecution() async {
        struct Shipments: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Priority", values: [false, true])
                RuleColumn("Destination", values: Destination.allCases)
            }

            var rows: some RuleRows {
                RuleRow.otherwise(0)
                RuleRow(valuesMatching: .value(true), .any, unresolvedBecause: "What is the priority fee?")
            }

            func perform(_ input: (Bool, Destination)) -> Int {
                Issue.record("An unresolved table reached the operation.")
                return 0
            }
        }

        let failures = await verificationFailures { await #verifyRules(Shipments()) }
        #expect(failures == [
            "Invalid decision table: Rule R2 is unresolved for (Priority=true, Destination=island). What is the priority fee?"
        ])
    }

    @Test
    func verificationFailsWhenAllCombinationsAreInfeasible() async {
        struct Counts: RuleTable {
            var columns: some RuleColumns { RuleColumn("Negative", values: [false, true]) }

            var rows: some RuleRows {
                RuleRow(values: true, infeasibleBecause: "Negative inputs are not accepted.")
                RuleRow(values: false, infeasibleBecause: "Processing of nonnegative inputs is suspended.")
            }

            func perform(_ negative: Bool) -> String {
                Issue.record("An infeasible rule reached the operation.")
                return "Accepted"
            }
        }

        let failures = await verificationFailures { await #verifyRules(Counts()) }
        #expect(failures == ["Invalid decision table: There are no executable test cases."])
    }
}

private extension RuleTableCombinationTests {
    enum Destination: CaseIterable {
        case island
        case local
    }

    struct Shipment: Equatable {
        let isPriority: Bool
        let destination: Destination
    }
}
