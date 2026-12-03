# ``TestDesign``

Apply QA techniques such as decision table testing and state transition testing in Swift Testing.

## Overview

Use a decision table when several conditions determine an outcome. For example, membership status and order subtotal can determine a shipping fee. Generate cases from representative values or supply a collection of orders you already have. Before running those cases, the verifier checks for combinations that have no matching rule or match more than one explicit rule.

Use state transition testing when an operation depends on the current state. In a playlist poll, a vote cast during nominations has no effect. Once voting opens, a track wins on its third distinct listener's vote. Pair each operation with an expectation to check the poll before the next listener acts.

## Topics

### Writing tests

- <doc:TestingRules>
- <doc:TestingTransitions>
