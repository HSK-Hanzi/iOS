//
//  VoiceDownloadPromptUITests.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// The launch prompt to download a better Mandarin voice: declining keeps it away for good,
/// postponing brings it back next launch, and accepting leads to the steps and to Settings.
@Suite(.terminatesApp)
final class VoiceDownloadPromptUITests: ZiliUITestCase {
  #if os(macOS)
    private static let settingsBundleID = "com.apple.systempreferences"
  #else
    private static let settingsBundleID = "com.apple.Preferences"
  #endif

  private var voicePrompt: VoiceDownloadPage { VoiceDownloadPage(test: self) }

  private var settings: XCUIApplication { XCUIApplication(bundleIdentifier: Self.settingsBundleID) }

  @Test
  func `Declining keeps the prompt away`() async throws {
    try await launch(voicePrompt: .fresh)
    try await voicePrompt.expectPrompt()
    try await voicePrompt.decline()

    try await launch(voicePrompt: .remembered)
    try await voicePrompt.expectNoPrompt("A declined prompt doesn't return on the next launch.")
  }

  @Test
  func `Postponing brings the prompt back next launch`() async throws {
    try await launch(voicePrompt: .fresh)
    try await voicePrompt.expectPrompt()
    try await voicePrompt.postpone()

    try await launch(voicePrompt: .remembered)
    try await voicePrompt.expectPrompt("A postponed prompt returns on the next launch.")
  }

  @Test
  func `Accepting leads to the guide and settings`() async throws {
    try await launch(voicePrompt: .fresh)
    try await voicePrompt.accept()

    #if os(macOS)
      // Settings opens straight away, with the guide in a window beside it.
      let opened = await settings.waitFor(isForeground)
      try #require(opened, "System Settings opens at Read & Speak.")
      try await voicePrompt.expectGuide("The guide opens in its own window beside Settings.")
    #else
      // Settings would cover the app, so the guide comes first, and opens Settings itself.
      try await voicePrompt.expectGuide("The guide sheet opens before Settings.")
      try #require(settings.state != .runningForeground, "Settings waits for the guide.")
      try await voicePrompt.openSettingsFromGuide()
      let opened = await settings.waitFor(isForeground)
      try #require(opened, "The guide opens Settings.")
      app.activate()
      try await voicePrompt.expectGuide("The guide is still there on returning from Settings.")
    #endif
  }

  isolated deinit {
    settings.terminate()
  }
}
