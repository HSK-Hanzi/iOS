//
//  SettingsUITests.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Driving Settings: clearing the missed tallies through the confirm-first dialog (which leaves the
/// reset disabled once there's nothing left to clear), and confirming the display pickers are present.
@Suite(.terminatesApp)
final class SettingsUITests: ZiliUITestCase {
  @Test
  func `Reset all missed clears and disables`() async throws {
    try await launch(seed: [.misses])
    try await goToSettings()

    // With misses seeded, the reset is offered; tapping it raises the confirm-first dialog.
    let reset = try await expect(AccessibilityID.settingsResetMissed, "The reset control.")
    try #require(reset.isEnabled, "Reset All Missed is enabled while misses exist.")

    try await tap(AccessibilityID.settingsResetMissed, "Reset All Missed.")
    try await confirmResetAllMissed()

    // Once the tallies are gone there's nothing to clear, so the reset disables itself.
    let disabled = await reset.waitFor(NSPredicate(format: "isEnabled == false"))
    try #require(disabled, "Reset All Missed disables once the missed tallies are cleared.")
    #expect(!reset.isEnabled, "Reset All Missed is disabled with no misses left.")
  }

  @Test
  func `Display pickers are present`() async throws {
    try await launch()
    try await goToSettings()

    try await expect(AccessibilityID.settingsScriptPicker, "The character-set picker.")
    try await expect(AccessibilityID.settingsRomanizationPicker, "The romanization picker.")
  }

  /// Taps the destructive confirm in the "Reset all missed…" dialog. The dialog surfaces differently
  /// per platform: on iOS a `confirmationDialog` is an action sheet, so its button lives under
  /// `app.sheets`; on macOS it presents inline, where the confirm shares the trigger's "Reset All
  /// Missed" label, so we take the last match of that label — the newly presented dialog button.
  private func confirmResetAllMissed() async throws {
    #if os(macOS)
      let confirmations = app.buttons.matching(identifier: "Reset All Missed")
      let found = await confirmations.firstMatch.wait()
      try #require(found, "The confirmation dialog's confirm button.")
      let confirm = confirmations.element(boundBy: confirmations.count - 1)
    #else
      let confirm = app.sheets.buttons["Reset All Missed"]
      let found = await confirm.wait()
      try #require(found, "The confirmation dialog's confirm button.")
    #endif
    confirm.forceTap()
  }
}
