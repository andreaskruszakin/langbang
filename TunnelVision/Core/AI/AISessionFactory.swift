import Foundation

#if canImport(FoundationModels) && !targetEnvironment(simulator)
import FoundationModels

public protocol AISessionFactory: Sendable {
    @available(iOS 26.0, *)
    func makeSession(
        instructions: String,
        tools: [any Tool],
        useCase: SystemLanguageModel.UseCase,
        guardrails: SystemLanguageModel.Guardrails?
    ) -> LanguageModelSession
}

public struct SystemAISessionFactory: AISessionFactory {
    public init() {}

    @available(iOS 26.0, *)
    public func makeSession(
        instructions: String,
        tools: [any Tool],
        useCase: SystemLanguageModel.UseCase,
        guardrails: SystemLanguageModel.Guardrails?
    ) -> LanguageModelSession {
        let model = SystemLanguageModel(
            useCase: useCase,
            guardrails: guardrails ?? .default
        )
        return LanguageModelSession(model: model, tools: tools, instructions: instructions)
    }
}
#else
public protocol AISessionFactory: Sendable {}

public struct SystemAISessionFactory: AISessionFactory {
    public init() {}
}
#endif
