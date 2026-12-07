//
//  DecisionTableCombinationTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign
import Testing

struct DecisionTableCombinationTests {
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
    func infeasibleShipmentsAreReportedBeforeShippingBegins() async {
        let table = DecisionTable<Shipment, Int>(
            DecisionCondition("Priority", \Shipment.isPriority),
            DecisionCondition("Destination", \Shipment.destination)
        ) {
            RuleRow(true, .island, infeasibleBecause: "Priority delivery is unavailable for island destinations.")
            RuleRow.otherwise(0)
        }
        let inputs = [Shipment(isPriority: true, destination: .local), Shipment(isPriority: true, destination: .island)]
        var performed: [Shipment] = []

        let failures = await verificationFailures {
            await #verifyRules(table, inputs: inputs, perform: { shipment in
                performed.append(shipment)
                return 0
            })
        }
        #expect(failures.count == 1)
        #expect(failures.first?.contains("R1 (Priority=true, Destination=island). Priority delivery is unavailable for island destinations.") == true)
        #expect(performed.isEmpty)
    }
}

private extension DecisionTableCombinationTests {
    enum Destination: CaseIterable {
        case island
        case local
    }

    struct Shipment: Hashable {
        let isPriority: Bool
        let destination: Destination
    }
}
