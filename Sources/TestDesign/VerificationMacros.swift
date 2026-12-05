/// Checks a rule table and records a Swift Testing expectation for each case.
///
/// Import `Testing` in the test file. A failed case reports its input and
/// outcome at this macro invocation. An invalid table produces one failure before
/// the operation runs. A failed comparison or thrown operation error affects only its case.
@freestanding(expression)
public macro verifyRules(_ table: RuleTable) = #externalMacro(module: "TestDesignMacros", type: "VerifyRulesMacro")

/// Awaits each feasible rule case in order and records its result at this macro invocation.
@freestanding(expression)
public macro verifyRules(_ table: AsyncRuleTable) = #externalMacro(module: "TestDesignMacros", type: "VerifyAsyncRulesMacro")

/// Checks a transition table and records a Swift Testing expectation for each cell.
///
/// Import `Testing` in the test file. Each failing cell identifies its source
/// and event at this macro invocation, including failures during preparation.
/// An invalid table produces one failure before any subject is created. After a
/// cell fails, verification continues with a fresh subject for the next cell.
@freestanding(expression)
public macro verifyTransitions(_ table: TransitionTable) = #externalMacro(module: "TestDesignMacros", type: "VerifyTransitionsMacro")

/// Awaits each transition cell in order and records its result at this macro invocation.
@freestanding(expression)
public macro verifyTransitions(_ table: AsyncTransitionTable) = #externalMacro(module: "TestDesignMacros", type: "VerifyAsyncTransitionsMacro")
