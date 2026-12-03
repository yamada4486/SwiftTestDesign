# ``TestDesign``

Apply QA techniques such as decision table testing and state transition testing in Swift Testing.

## Overview

Use a decision table when several conditions determine an outcome. For example, membership status and order subtotal can determine a shipping fee. Generate cases from representative values or supply a collection of orders you already have. Before running those cases, the verifier checks for combinations that have no matching rule or match more than one explicit rule.

Use state transition testing when an operation depends on the current state. Each event pairs an operation with an expectation that runs before the next event. For example, pressing a copier's copy button should leave it off when it has no power and start a job when it is idle.

## Topics

### Writing tests

- <doc:TestingRules>
- <doc:TestingTransitions>
