# ``TestDesign``

Apply QA techniques such as decision table testing and state transition testing in Swift Testing.

## Overview

Use a decision table when several conditions determine an outcome. For example, membership status and order subtotal can determine a shipping fee. Generate cases from representative values or supply a collection of orders you already have. Before running those cases, the verifier checks for combinations that have no matching rule or match more than one explicit rule.

Use a state transition table when an object's response to an event depends on its current state. Define each state by observable properties, choose the initial state, and declare the transitions. For every state and event pair, the verifier follows a path from the initial state on a fresh subject, then sends the event and checks the resulting state. An omitted transition expects the subject to stay in its source state.

Bind a specification to the operation under test with ``RuleTable`` or ``TransitionTable``. In a Swift Testing test, `#verifyRules(ruleTable)` and `#verifyTransitions(transitionTable)` record one expectation per case at the macro call site.

## Topics

### Writing tests

- <doc:TestingRules>
- <doc:TestingTransitions>

### Decision tables

- ``RuleColumns``
- ``RuleColumn``
- ``RuleMatch``
- ``RuleRow``
- ``RuleArrayRow``
- ``DecisionTable``
- ``RuleTable``
- ``AsyncRuleTable``

### State transition tables

- ``TransitionStates``
- ``TransitionField``
- ``TransitionState``
- ``TransitionTableDefinition``
- ``TransitionEvent``
- ``TransitionTable``
- ``AsyncTransitionTable``
