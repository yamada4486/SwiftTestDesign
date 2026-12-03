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
    func verifiesFeasibleShipmentsInDeclarationOrder() async throws {
        var shipments: [Shipment] = []
        var observations: [(Int, Int)] = []
        try await verifyRules(
            Column("Priority", values: [true, false]),
            Column("Destination", values: Destination.allCases)
        ) {
            Rule(true, .local, action: 100)
            Rule(true, .island, infeasibleBecause: "Priority delivery is unavailable for island destinations.")
            Rule(false, .island, action: 200)
            Otherwise(0)
        } perform: { priority, destination in
            shipments.append(Shipment(isPriority: priority, destination: destination))
            return shipments.count
        } expect: { actual, expected in
            await Task.yield()
            observations.append((actual, expected))
        }
        #expect(shipments == [
            Shipment(isPriority: true, destination: .local),
            Shipment(isPriority: false, destination: .island),
            Shipment(isPriority: false, destination: .local)
        ])
        #expect(observations.elementsEqual([(1, 100), (2, 200), (3, 0)], by: ==))
    }

    @Test
    func infeasibleShipmentsAreReportedBeforeShippingBegins() {
        let table = DecisionTable<Shipment, Int>(
            Condition("Priority", \Shipment.isPriority),
            Condition("Destination", \Shipment.destination)
        ) {
            Rule(true, .island, infeasibleBecause: "Priority delivery is unavailable for island destinations.")
            Otherwise(0)
        }
        let inputs = [Shipment(isPriority: true, destination: .local), Shipment(isPriority: true, destination: .island)]
        var performed: [Shipment] = []

        #expect {
            try verifyRules(table, inputs: inputs) { shipment in
                performed.append(shipment)
                return 0
            } expect: { _, _ in }
        } throws: { error in
            guard let error = error as? TestDesignError else { return false }
            return error.description.contains("R1 (Priority=true, Destination=island). Priority delivery is unavailable for island destinations.")
        }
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
