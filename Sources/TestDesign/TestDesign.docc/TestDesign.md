# ``TestDesign``

Test combinations of inputs and changes of state with Swift Testing.

## Overview

Use a ``RuleTable`` when an expected outcome depends on several conditions. Declare representative inputs in `columns` and their expected outcomes in `rows`. The verifier checks for missing and overlapping rules, then calls `perform(_:)` once for each feasible combination. For example, six rules can specify the shipping fees for 16 orders. See <doc:TestingRules>.

Use a ``TransitionTable`` when an event's effect depends on the subject's current state. List the subject’s observed key paths in `values`, give their expected values for each state in `states`, and declare the transitions in `events`. For each state and event pair, the verifier takes a fresh `initialSubject` to the source state and calls `perform(_:_:)` to send the event. An omitted transition expects the subject to stay in its source state. See <doc:TestingTransitions>.

Import `TestDesign` and `Testing` in your test file. Both verification macros work with synchronous, asynchronous, and throwing table methods. Use `await #verifyRules(table)` or `await #verifyTransitions(table)` in an asynchronous test. An invalid declaration produces one failure at the macro call site. A valid table records one expectation per feasible combination or transition cell.

To validate a specification on its own, call `try table.validate()`. Both table types check their declarations without calling `perform` or `expect`.

## Topics

### Writing tests

- <doc:TestingRules>
- <doc:TestingTransitions>

### Decision tables

- ``RuleTable``
- ``RuleColumn``
- ``RuleRow``
- ``verifyRules(_:)``

### State transition tables

- ``TransitionTable``
- ``TransitionStateFields``
- ``TransitionState``
- ``TransitionEvent``
- ``verifyTransitions(_:)``

### Matching and diagnostics

- ``RuleMatch``
- ``TestDesignError``
