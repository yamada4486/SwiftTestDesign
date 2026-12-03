# ``TestDesign``

Check combinations of business rules and sequences of state changes with Swift Testing.

## Overview

Use a decision table when several conditions determine an outcome. For example, membership status and order subtotal can determine a shipping fee. Give each condition a set of representative values to generate the test cases, or classify a collection of orders you already have.

Use an event sequence when an operation depends on the current state. For example, press a copier's copy button before and after turning it on, then check the state immediately after each press.

## Topics

### Writing tests

- <doc:TestingRules>
- <doc:TestingTransitions>
