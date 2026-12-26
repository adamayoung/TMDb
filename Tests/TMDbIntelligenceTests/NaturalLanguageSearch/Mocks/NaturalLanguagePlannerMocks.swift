//
//  NaturalLanguagePlannerMocks.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
@testable import TMDb
@testable import TMDbIntelligence

///
/// A minimal lock-guarded box, so the small planner doubles below can be shared
/// across concurrent callers without each repeating the lock boilerplate.
///
private final class Locked<Value>: @unchecked Sendable {

    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) {
        self.value = value
    }

    func withLock<R>(_ body: (inout Value) -> R) -> R {
        lock.lock()
        defer { lock.unlock() }
        return body(&value)
    }

}

final class MockPersonNameExtractor: PersonNameExtracting, Sendable {
    private struct Storage {
        var result: [String] = []
        var resultsByPrompt: [String: [String]] = [:]
        var calls: [String] = []
    }

    private let state = Locked(Storage())
    var result: [String] {
        get { state.withLock { $0.result } }
        set { state.withLock { $0.result = newValue } }
    }

    /// Names for particular prompts. Any other prompt gets ``result``.
    var resultsByPrompt: [String: [String]] {
        get { state.withLock { $0.resultsByPrompt } }
        set { state.withLock { $0.resultsByPrompt = newValue } }
    }

    var calls: [String] {
        state.withLock { $0.calls }
    }

    func people(in prompt: String) -> [String] {
        state.withLock { storage in
            storage.calls.append(prompt)
            return storage.resultsByPrompt[prompt] ?? storage.result
        }
    }
}

final class MockPromptLanguageDetector: PromptLanguageDetecting, Sendable {
    private struct Storage {
        var isNonEnglish = false
        var calls: [String] = []
    }

    private let state = Locked(Storage())
    var isNonEnglish: Bool {
        get { state.withLock { $0.isNonEnglish } }
        set { state.withLock { $0.isNonEnglish = newValue } }
    }

    var calls: [String] {
        state.withLock { $0.calls }
    }

    func isConfidentlyNonEnglish(_ prompt: String) -> Bool {
        state.withLock { storage in
            storage.calls.append(prompt)
            return storage.isNonEnglish
        }
    }
}

final class MockIntentClassifier: IntentClassifying, Sendable {
    private let state = Locked<SearchPlan.Intent?>(nil)
    var intent: SearchPlan.Intent? {
        get { state.withLock { $0 } }
        set { state.withLock { $0 = newValue } }
    }

    func classify(_ prompt: String) -> SearchPlan.Intent? {
        intent
    }
}

final class MockDeterministicSearchPlanning: DeterministicSearchPlanning, Sendable {
    private struct Storage {
        var plan: SearchPlan?
        var tentativePlan: SearchPlan?
        var calls: [String] = []
    }

    private let state = Locked(Storage())
    var plan: SearchPlan? {
        get { state.withLock { $0.plan } }
        set { state.withLock { $0.plan = newValue } }
    }

    var tentativePlan: SearchPlan? {
        get { state.withLock { $0.tentativePlan } }
        set { state.withLock { $0.tentativePlan = newValue } }
    }

    var calls: [String] {
        state.withLock { $0.calls }
    }

    func confidentPlan(for prompt: String) -> SearchPlan? {
        state.withLock { storage in
            storage.calls.append(prompt)
            return storage.plan
        }
    }

    func tentativePlan(for _: String) -> SearchPlan? {
        tentativePlan
    }
}
