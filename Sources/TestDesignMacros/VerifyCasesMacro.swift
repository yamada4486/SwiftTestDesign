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

protocol VerifyCasesMacro: ExpressionMacro {
    static func call(_ table: ExprSyntax, arguments: LabeledExprListSyntax) -> FunctionCallExprSyntax
}

enum VerifyRulesMacro: VerifyCasesMacro {
    static func call(_ table: ExprSyntax, arguments: LabeledExprListSyntax) -> FunctionCallExprSyntax {
        FunctionCallExprSyntax(callee: ExprSyntax("TestDesign::_verifyRules")) {
            LabeledExprSyntax(expression: table)
            arguments
        }
    }
}

enum VerifyTransitionsMacro: VerifyCasesMacro {
    static func call(_ table: ExprSyntax, arguments: LabeledExprListSyntax) -> FunctionCallExprSyntax {
        let method: ExprSyntax = "((\(table)) as TestDesign::TransitionTable)._verifyCases"
        return FunctionCallExprSyntax(callee: method) {
            arguments
        }
    }
}

extension VerifyCasesMacro {
    static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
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
        let arguments = LabeledExprListSyntax {
            LabeledExprSyntax(label: "report", expression: report)
                .with(\.trailingComma, table.trailingComma)
            node.arguments.dropFirst()
        }
        var invocation = call(table.expression.trimmed, arguments: arguments)
        invocation.trailingClosure = node.trailingClosure
        invocation.additionalTrailingClosures = node.additionalTrailingClosures
        return ExprSyntax(invocation)
    }
}
