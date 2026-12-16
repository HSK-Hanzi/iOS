//
//  SettingsPage.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Settings: the display pickers (character set, romanization), the "Reset All Missed" control with
/// its confirm-first dialog, and the link out to About.
struct SettingsPage: Page {
  let test: ZiliUITestCase

  /// The character-set (script) picker.
  var scriptPicker: XCUIElement { el(AccessibilityID.settingsScriptPicker) }

  /// The romanization picker.
  var romanizationPicker: XCUIElement { el(AccessibilityID.settingsRomanizationPicker) }

  /// The "Reset All Missed" control, disabled once nothing is left to clear.
  var resetMissed: XCUIElement { el(AccessibilityID.settingsResetMissed) }

  /// Reaches Settings (its tab on iOS, its window via ⌘, on macOS) and waits for it.
  @discardableResult
  static func open(_ test: ZiliUITestCase) async throws -> Self {
    try await test.goToSettings()
    return Self(test: test)
  }

  /// Asserts both display pickers are present.
  func expectDisplayPickers() async throws {
    try await test.expect(AccessibilityID.settingsScriptPicker, "The character-set picker.")
    try await test.expect(AccessibilityID.settingsRomanizationPicker, "The romanization picker.")
  }

  /// Taps "Reset All Missed", raising its confirmation dialog.
  func tapResetMissed() async throws {
    try await test.tap(AccessibilityID.settingsResetMissed, "Reset All Missed.")
  }

  /// Confirms the "Reset all missed…" dialog. It surfaces differently per platform: on iOS a
  /// `confirmationDialog` is an action sheet, so its button lives under `app.sheets`; on macOS it
  /// presents inline, where the confirm shares the trigger's "Reset All Missed" label, so the last
  /// match of that label — the newly presented dialog button — is taken.
  func confirmResetMissed() async throws {
    #if os(macOS)
      let confirmations = test.app.buttons.matching(identifier: "Reset All Missed")
      let found = await confirmations.firstMatch.wait()
      try #require(found, "The confirmation dialog's confirm button.")
      let confirm = confirmations.element(boundBy: confirmations.count - 1)
    #else
      let confirm = test.app.sheets.buttons["Reset All Missed"]
      let found = await confirm.wait()
      try #require(found, "The confirmation dialog's confirm button.")
    #endif
    confirm.forceTap()
  }

  /// Opens the About screen. About carries no accessibility identifiers of its own, so this only
  /// taps the link; callers assert on About's rendered content directly.
  func openAbout() async throws {
    try await test.tap(AccessibilityID.settingsAbout, "The About link.")
  }
}
