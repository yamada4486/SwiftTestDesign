//
//  VerifyCasesMacro.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

@main
struct TestDesignPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        VerifyRulesMacro.self,
        VerifyTransitionsMacro.self
    ]
}

enum VerifyRulesMacro: ExpressionMacro {
    static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        let (table, report) = try verificationArguments(of: node, in: context)
        return "TestDesign::_verifyRules(\(table.expression.trimmed), report: \(report))"
    }
}

enum VerifyTransitionsMacro: ExpressionMacro {
    static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        let (table, report) = try verificationArguments(of: node, in: context)
        let method: ExprSyntax = "((\(table.expression.trimmed)) as TestDesign::TransitionTable)._verifyCases"
        return ExprSyntax(FunctionCallExprSyntax(
            callee: method,
            trailingClosure: node.trailingClosure,
            additionalTrailingClosures: node.additionalTrailingClosures
        ) {
            LabeledExprSyntax(label: "report", expression: report)
                .with(\.trailingComma, table.trailingComma)
            node.arguments.dropFirst()
        })
    }
}

private func verificationArguments(
    of node: some FreestandingMacroExpansionSyntax, in context: some MacroExpansionContext
) throws -> (table: LabeledExprSyntax, report: ExprSyntax) {
    guard let table = node.arguments.first,
          let location = context.location(of: node),
          let path = context.location(of: node, at: .afterLeadingTrivia, filePathMode: .filePath) else {
        throw MacroExpansionErrorMessage("Expected a table at a known source location.")
    }
    let report: ExprSyntax = """
        { casePassed, detail in
            #Testing::expect(casePassed, Testing::Comment(rawValue: detail), sourceLocation: Testing::SourceLocation(
                fileID: \(location.file), filePath: \(path.file), line: \(location.line), column: \(location.column)
            ))
        }
        """
    return (table, report)
}
