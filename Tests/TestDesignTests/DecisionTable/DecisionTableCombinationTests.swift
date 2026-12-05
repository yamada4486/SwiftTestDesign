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
        var shipments: [Shipment] = []
        let columns = RuleColumns {
            RuleColumn("Priority", values: [true, false])
            RuleColumn("Destination", values: Destination.allCases)
        }
        let table = AsyncRuleTable(columns: columns, rows: [
            .init(true, .local, action: 100),
            .init(true, .island, infeasibleBecause: "Priority delivery is unavailable for island destinations."),
            .init(false, .island, action: 200),
            .otherwise(0)
        ]) { priority, destination in
            await Task.yield()
            shipments.append(Shipment(isPriority: priority, destination: destination))
            if priority { return 100 }
            return destination == .island ? 200 : 0
        }

        await #verifyRules(table)
        #expect(shipments == [
            Shipment(isPriority: true, destination: .local),
            Shipment(isPriority: false, destination: .island),
            Shipment(isPriority: false, destination: .local)
        ])
    }

    @Test
    func infeasibleShipmentsAreReportedBeforeShippingBegins() {
        let table = DecisionTable<Shipment, Int>(
            DecisionCondition("Priority", \Shipment.isPriority),
            DecisionCondition("Destination", \Shipment.destination)
        ) {
            RuleRow(true, .island, infeasibleBecause: "Priority delivery is unavailable for island destinations.")
            RuleRow.otherwise(0)
        }
        let inputs = [Shipment(isPriority: true, destination: .local), Shipment(isPriority: true, destination: .island)]
        var performed: [Shipment] = []

        let ruleTable = RuleTable(table, inputs: inputs) { shipment in
            performed.append(shipment)
            return 0
        }
        let failures = verificationFailures { #verifyRules(ruleTable) }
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
