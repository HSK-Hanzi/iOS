//
//  AgeRangeRequest.swift
//  Zili
//

import Observation
import SwiftUI
#if canImport(DeclaredAgeRange)
  import DeclaredAgeRange
#endif

extension View {
  /// Asks the system once per install for the user's declared age range, as California's Digital
  /// Age Assurance Act (Civil Code § 1798.501) requires of apps distributed through the App Store.
  ///
  /// The app has no age-dependent behavior, so the response is discarded. Only the fact that a
  /// request was made is stored, in local defaults, so the prompt never repeats. Only one window
  /// asks at a time, and a request that ends before the system answers, such as one cancelled or
  /// made offline, is retried on a later launch. ``AgeRangeGate`` tells the launch's other prompts
  /// when the request is over.
  ///
  /// - Parameter isEnabled: Pass `false` in UI tests, unit-test hosts, previews, and any build
  ///   distributed outside the App Store.
  func requestsAgeRangeOnce(isEnabled: Bool = true) -> some View {
    #if canImport(DeclaredAgeRange)
      modifier(AgeRangeRequest(isEnabled: isEnabled))
    #else
      self
    #endif
  }
}

/// Whether this launch's age-range request is over, so a prompt of another kind can wait its turn
/// instead of competing with the system sheet.
@MainActor
@Observable
final class AgeRangeGate {
  static let shared = AgeRangeGate()

  /// Whether no age-range request is pending: it finished, was skipped, or can't be made here.
  private(set) var isSettled: Bool = {
    #if canImport(DeclaredAgeRange)
      false
    #else
      true
    #endif
  }()

  /// Whether a window's request is awaiting the system's answer, so others don't ask meanwhile.
  fileprivate var isClaimed = false

  fileprivate func settle() { isSettled = true }
}

#if canImport(DeclaredAgeRange)
  private struct AgeRangeRequest: ViewModifier {
    let isEnabled: Bool

    @AppStorage("ageRangeRequested")
    private var requested = false

    @Environment(\.requestAgeRange)
    private var requestAgeRange

    func body(content: Content) -> some View {
      content.task(id: isEnabled) { await requestIfNeeded() }
    }

    private func requestIfNeeded() async {
      let gate = AgeRangeGate.shared
      guard isEnabled, !requested else {
        gate.settle()
        return
      }
      guard !gate.isClaimed else { return }
      gate.isClaimed = true
      defer {
        gate.isClaimed = false
        gate.settle()
      }
      do {
        _ = try await requestAgeRange(ageGates: 13, 16, 18)
        requested = true
      } catch let error as AgeRangeService.Error {
        // The system's own answers end the request; anything else, such as a network failure, is
        // retried on a later launch.
        requested = [.notAvailable, .invalidAccount, .declinedOnboarding].contains(error)
      } catch {
        // Cancelled before the system answered: a later launch asks again.
      }
    }
  }
#endif
