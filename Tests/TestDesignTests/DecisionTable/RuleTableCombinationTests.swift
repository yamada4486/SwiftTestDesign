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
                RuleRow(true, .local, action: 100)
                RuleRow(true, .island, infeasibleBecause: "Priority delivery is unavailable for island destinations.")
                RuleRow(false, .island, action: 200)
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
    func unresolvedRulesReportTheirNumberAndQuestionBeforeExecution() async {
        struct Counts: RuleTable {
            var columns: some RuleColumns { RuleColumn("Negative", values: [false, true]) }

            var rows: some RuleRows {
                RuleRow.otherwise("Accepted")
                RuleRow(true, unresolvedBecause: "Should a negative count be treated as a return?")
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
    func verificationFailsWhenAllCombinationsAreInfeasible() async {
        struct Counts: RuleTable {
            var columns: some RuleColumns { RuleColumn("Negative", values: [false, true]) }

            var rows: some RuleRows {
                RuleRow(true, infeasibleBecause: "Negative inputs are not accepted.")
                RuleRow(false, infeasibleBecause: "Processing of nonnegative inputs is suspended.")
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
