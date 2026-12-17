//
//  LoadFailureUITests.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// The lexicon-load failure gate: when the language database can't be opened, the app shows a
/// retry screen, and retrying — which fails again while the forced-failure flag persists — keeps
/// that screen wired rather than dead-ending.
@Suite(.terminatesApp)
final class LoadFailureUITests: ZiliUITestCase {
  @Test
  func `Load failure shows retry`() async throws {
    try await launch(failLexiconLoad: true)

    // The forced load failure surfaces the retry screen instead of any feature content.
    try await expect(AccessibilityID.loadFailureRetry, "The load-failure retry screen.")

    // Retrying re-attempts the load, which fails again, so the retry path holds the failure screen.
    try await tap(AccessibilityID.loadFailureRetry, "Try Again.")
    try await expect(AccessibilityID.loadFailureRetry, "The retry keeps the failure screen wired.")
  }
}
