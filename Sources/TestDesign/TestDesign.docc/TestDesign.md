# ``TestDesign``

Apply QA techniques such as decision table testing and state transition testing in Swift Testing.

## Overview

Two destinations, two shipping services, two membership statuses, and two order subtotals give 16 combinations to test. With one Swift Testing method per combination, four methods assert the same $25 fee for international express. A single ``RuleTable`` test groups those four orders into one row and uses six rows to check all 16 fees. For the individual test methods and the full table, see <doc:TestingRules>.

The verifier generates one test case for each feasible combination of representative column values. Before running the cases, it checks for combinations that have no matching rule or match more than one explicit rule.

Use a type conforming to ``TransitionTable`` when an object's response to an event depends on its current state. Declare the observed fields, choose the initial state, and write `var states: some StateRows` and `var events: some EventRows` to describe the states and transitions. For every state and event pair, the verifier follows a path from the initial state on a fresh subject, then sends the event and checks the resulting state. An omitted transition expects the subject to stay in its source state.

Define `columns`, `rows`, and `perform` in a type conforming to ``RuleTable``. Call `await #verifyRules(table)` for both synchronous and asynchronous operations. For a ``TransitionTable``, pass the table, a subject factory, and an event handler to `#verifyTransitions`. Both macros record one Swift Testing expectation per case at the macro call site.

## Topics

### Writing tests

- <doc:TestingRules>
- <doc:TestingTransitions>

### Decision tables

- ``RuleTable``
- ``RuleColumn``
- ``RuleMatch``
- ``RuleRow``

### State transition tables

- ``TransitionTable``
- ``TransitionFields``
- ``TransitionField``
- ``TransitionState``
- ``TransitionEvent``
- ``TransitionStates``
