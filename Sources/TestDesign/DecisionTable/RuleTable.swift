/// The verification function stored by a rule table with synchronous operations.
public typealias SynchronousRuleExecution = ((_ passed: Bool, _ detail: String) -> Void) -> Void

/// The verification function stored by a rule table with asynchronous operations.
public typealias AsynchronousRuleExecution = nonisolated(nonsending) ((_ passed: Bool, _ detail: String) -> Void) async -> Void

/// A decision table and the operation to run for each feasible case.
///
/// Pass the table to `#verifyRules` to record one Swift Testing expectation per case.
/// The default comparison uses `==`. Pass a key path to `expect:` to compare a
/// property of the result, or a closure to define what counts as a match.
/// Returning `false` or throwing from the closure fails the case.
///
/// When `perform:` or `expect:` is asynchronous, use `await #verifyRules(table)`.
/// Each case finishes its operation and comparison before the next case starts.
/// For an asynchronous operation, pass a sendable key path or use an isolated
/// comparison closure to read an actor-isolated property.
public struct RuleTable<Execution> {
    private let run: Execution
}

extension RuleTable where Execution == SynchronousRuleExecution {
    /// Uses typed columns and rule rows, passing one representative input per column to `perform`.
    public init<each Input, each Value, Outcome: Equatable & Sendable>(
        columns: RuleColumns<(repeat each Input), repeat each Value>,
        rows: [RuleRow<Outcome, repeat each Value>],
        perform: @escaping (repeat each Input) throws -> Outcome
    ) {
        self.init(columns: columns, rows: rows, perform: perform, expect: { $0 == $1 })
    }

    /// Compares the selected property of each result with the matching row's outcome using `==`.
    public init<each Input, each Value, Actual, Outcome: Equatable & Sendable>(
        columns: RuleColumns<(repeat each Input), repeat each Value>,
        rows: [RuleRow<Outcome, repeat each Value>],
        perform: @escaping (repeat each Input) throws -> Actual,
        expect: KeyPath<Actual, Outcome>
    ) {
        self.init(columns: columns, rows: rows) { (inputs: repeat each Input) in
            try perform(repeat each inputs)[keyPath: expect]
        }
    }

    /// Uses typed columns and rule rows, passing one representative input per column to `perform`.
    /// Calls `expect` with the operation's result and the matching row's expected outcome.
    public init<each Input, each Value, Actual, Outcome: Sendable>(
        columns: RuleColumns<(repeat each Input), repeat each Value>,
        rows: [RuleRow<Outcome, repeat each Value>],
        perform: @escaping (repeat each Input) throws -> Actual,
        expect: @escaping (Actual, Outcome) throws -> Bool
    ) {
        self.init(cases: { try columns.cases(for: rows) }, expect: expect) { inputs in
            try perform(repeat each inputs)
        }
    }

    /// Uses a homogeneous column array and rule rows, passing inputs to `perform` in column order.
    public init<Value, Input, Outcome: Equatable & Sendable>(
        columns: [RuleColumn<Value, Input>],
        rows: [RuleArrayRow<Value, Outcome>],
        perform: @escaping ([Input]) throws -> Outcome
    ) {
        self.init(columns: columns, rows: rows, perform: perform, expect: { $0 == $1 })
    }

    /// Passes the column inputs as an array to `perform`.
    /// Compares the property at `expect` with the matching row's outcome using `==`.
    public init<Value, Input, Actual, Outcome: Equatable & Sendable>(
        columns: [RuleColumn<Value, Input>],
        rows: [RuleArrayRow<Value, Outcome>],
        perform: @escaping ([Input]) throws -> Actual,
        expect: KeyPath<Actual, Outcome>
    ) {
        self.init(columns: columns, rows: rows) { inputs in
            try perform(inputs)[keyPath: expect]
        }
    }

    /// Uses a homogeneous column array and rule rows, passing inputs to `perform` in column order.
    /// Calls `expect` with the operation's result and the matching row's expected outcome.
    public init<Value, Input, Actual, Outcome: Sendable>(
        columns: [RuleColumn<Value, Input>],
        rows: [RuleArrayRow<Value, Outcome>],
        perform: @escaping ([Input]) throws -> Actual,
        expect: @escaping (Actual, Outcome) throws -> Bool
    ) {
        self.init(cases: { try decisionCases(columns: columns, rows: rows) }, expect: expect, perform: perform)
    }

    /// Classifies the supplied input array and checks rule coverage before running the operation.
    public init<Input, Outcome: Equatable & Sendable>(
        _ table: DecisionTable<Input, Outcome>, inputs: [Input],
        perform: @escaping (Input) throws -> Outcome
    ) {
        self.init(table, inputs: inputs, perform: perform, expect: { $0 == $1 })
    }

    /// Compares the selected property of the result for each supplied input with its row's outcome using `==`.
    public init<Input, Actual, Outcome: Equatable & Sendable>(
        _ table: DecisionTable<Input, Outcome>, inputs: [Input],
        perform: @escaping (Input) throws -> Actual,
        expect: KeyPath<Actual, Outcome>
    ) {
        self.init(table, inputs: inputs) { input in
            try perform(input)[keyPath: expect]
        }
    }

    /// Classifies the supplied input array and checks rule coverage before running the operation.
    /// Calls `expect` with the operation's result and the matching row's expected outcome.
    public init<Input, Actual, Outcome: Sendable>(
        _ table: DecisionTable<Input, Outcome>, inputs: [Input],
        perform: @escaping (Input) throws -> Actual,
        expect: @escaping (Actual, Outcome) throws -> Bool
    ) {
        self.init(cases: { try table.rows(for: inputs) }, expect: expect, perform: perform)
    }

    private init<Input, Actual, Outcome>(
        cases: @escaping () throws -> [DecisionCase<Input, Outcome>],
        expect: @escaping (Actual, Outcome) throws -> Bool,
        perform: @escaping (Input) throws -> Actual
    ) {
        run = { report in
            do {
                for row in try cases() {
                    let actual: Actual
                    do {
                        actual = try perform(row.inputs)
                    } catch {
                        report(false, "\(row.context), operation threw \(error).")
                        continue
                    }
                    let detail = "\(row.context), actual \(String(reflecting: actual))"
                    do {
                        let passed = try expect(actual, row.expected)
                        report(passed, "\(detail).")
                    } catch {
                        report(false, "\(detail), comparison threw \(error).")
                    }
                }
            } catch {
                report(false, "Invalid decision table: \(error)")
            }
        }
    }

    /// Reports each case's outcome to the `#verifyRules` macro.
    public func _verifyCases(_ report: (_ passed: Bool, _ detail: String) -> Void) {
        run(report)
    }
}

extension RuleTable where Execution == AsynchronousRuleExecution {
    /// Uses typed columns and rule rows, passing one representative input per column to `perform`.
    public init<each Input, each Value, Outcome: Equatable & Sendable>(
        columns: RuleColumns<(repeat each Input), repeat each Value>,
        rows: [RuleRow<Outcome, repeat each Value>],
        perform: @escaping @isolated(any) (repeat each Input) async throws -> Outcome
    ) {
        self.init(columns: columns, rows: rows, perform: perform, expect: { $0 == $1 })
    }

    /// Awaits each result and compares its selected property with the matching row's outcome using `==`.
    public init<each Input, each Value, Actual: Sendable, Outcome: Equatable & Sendable>(
        columns: RuleColumns<(repeat each Input), repeat each Value>,
        rows: [RuleRow<Outcome, repeat each Value>],
        perform: @escaping @isolated(any) (repeat each Input) async throws -> Actual,
        expect: KeyPath<Actual, Outcome> & Sendable
    ) {
        self.init(columns: columns, rows: rows) { (inputs: repeat each Input) in
            try await perform(repeat each inputs)[keyPath: expect]
        }
    }

    /// Uses typed columns and rule rows, passing one representative input per column to `perform`.
    /// Calls `expect` with the operation's result and the matching row's expected outcome.
    public init<each Input, each Value, Actual: Sendable, Outcome: Sendable>(
        columns: RuleColumns<(repeat each Input), repeat each Value>,
        rows: [RuleRow<Outcome, repeat each Value>],
        perform: @escaping @isolated(any) (repeat each Input) async throws -> Actual,
        expect: @escaping @isolated(any) (Actual, Outcome) async throws -> Bool
    ) {
        self.init(cases: { try columns.cases(for: rows) }, expect: expect) { inputs in
            try await perform(repeat each inputs)
        }
    }

    /// Uses a homogeneous column array and rule rows, passing inputs to `perform` in column order.
    public init<Value, Input, Outcome: Equatable & Sendable>(
        columns: [RuleColumn<Value, Input>],
        rows: [RuleArrayRow<Value, Outcome>],
        perform: @escaping @isolated(any) ([Input]) async throws -> Outcome
    ) {
        self.init(columns: columns, rows: rows, perform: perform, expect: { $0 == $1 })
    }

    /// Passes the column inputs as an array to `perform` and awaits its result.
    /// Compares the property at `expect` with the matching row's outcome using `==`.
    public init<Value, Input, Actual: Sendable, Outcome: Equatable & Sendable>(
        columns: [RuleColumn<Value, Input>],
        rows: [RuleArrayRow<Value, Outcome>],
        perform: @escaping @isolated(any) ([Input]) async throws -> Actual,
        expect: KeyPath<Actual, Outcome> & Sendable
    ) {
        self.init(columns: columns, rows: rows) { inputs in
            try await perform(inputs)[keyPath: expect]
        }
    }

    /// Uses a homogeneous column array and rule rows, passing inputs to `perform` in column order.
    /// Calls `expect` with the operation's result and the matching row's expected outcome.
    public init<Value, Input, Actual: Sendable, Outcome: Sendable>(
        columns: [RuleColumn<Value, Input>],
        rows: [RuleArrayRow<Value, Outcome>],
        perform: @escaping @isolated(any) ([Input]) async throws -> Actual,
        expect: @escaping @isolated(any) (Actual, Outcome) async throws -> Bool
    ) {
        self.init(cases: { try decisionCases(columns: columns, rows: rows) }, expect: expect, perform: perform)
    }

    /// Classifies the supplied input array and checks rule coverage before running the operation.
    public init<Input, Outcome: Equatable & Sendable>(
        _ table: DecisionTable<Input, Outcome>, inputs: [Input],
        perform: @escaping @isolated(any) (Input) async throws -> Outcome
    ) {
        self.init(table, inputs: inputs, perform: perform, expect: { $0 == $1 })
    }

    /// Awaits the result for each supplied input and compares its selected property with its row's outcome using `==`.
    public init<Input, Actual: Sendable, Outcome: Equatable & Sendable>(
        _ table: DecisionTable<Input, Outcome>, inputs: [Input],
        perform: @escaping @isolated(any) (Input) async throws -> Actual,
        expect: KeyPath<Actual, Outcome> & Sendable
    ) {
        self.init(table, inputs: inputs) { input in
            try await perform(input)[keyPath: expect]
        }
    }

    /// Classifies the supplied input array and checks rule coverage before running the operation.
    /// Calls `expect` with the operation's result and the matching row's expected outcome.
    public init<Input, Actual: Sendable, Outcome: Sendable>(
        _ table: DecisionTable<Input, Outcome>, inputs: [Input],
        perform: @escaping @isolated(any) (Input) async throws -> Actual,
        expect: @escaping @isolated(any) (Actual, Outcome) async throws -> Bool
    ) {
        self.init(cases: { try table.rows(for: inputs) }, expect: expect, perform: perform)
    }

    private init<Input: Sendable, Actual: Sendable, Outcome: Sendable>(
        cases: @escaping () throws -> [DecisionCase<Input, Outcome>],
        expect: @escaping @isolated(any) (Actual, Outcome) async throws -> Bool,
        perform: @escaping @isolated(any) (Input) async throws -> Actual
    ) {
        run = { report in
            do {
                for row in try cases() {
                    let actual: Actual
                    do {
                        actual = try await perform(row.inputs)
                    } catch {
                        report(false, "\(row.context), operation threw \(error).")
                        continue
                    }
                    let detail = "\(row.context), actual \(String(reflecting: actual))"
                    do {
                        let passed = try await expect(actual, row.expected)
                        report(passed, "\(detail).")
                    } catch {
                        report(false, "\(detail), comparison threw \(error).")
                    }
                }
            } catch {
                report(false, "Invalid decision table: \(error)")
            }
        }
    }

    /// Reports each case's outcome to the `#verifyRules` macro.
    public nonisolated(nonsending) func _verifyCases(_ report: (_ passed: Bool, _ detail: String) -> Void) async {
        await run(report)
    }
}

/// A rule table with asynchronous verification, also constructible with `RuleTable(...)`.
public typealias AsyncRuleTable = RuleTable<AsynchronousRuleExecution>

private extension DecisionCase {
    var context: String {
        "\(describe()), inputs \(String(reflecting: inputs)): expected \(String(reflecting: expected))"
    }
}
