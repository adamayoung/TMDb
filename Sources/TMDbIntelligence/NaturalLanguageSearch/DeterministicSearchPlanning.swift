//
//  DeterministicSearchPlanning.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// A deterministic, synchronous planner that returns a confident ``SearchPlan``
/// or `nil` to abstain (let the fallback decide).
///
protocol DeterministicSearchPlanning: Sendable {

    func confidentPlan(for prompt: String) -> SearchPlan?

    /// A plan for a prompt that ``confidentPlan(for:)`` abstained from, better
    /// than searching for the prompt as a title but worse than asking the fallback.
    func tentativePlan(for prompt: String) -> SearchPlan?

}
