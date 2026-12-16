//
//  VoiceOverSession.swift
//  ZiliUITests
//

import Testing
import XCUIAutomation

/// VoiceOver, switched on for the length of one walk and guaranteed off afterwards.
///
/// The service speaks through the host the moment it is enabled, and would keep speaking if a walk
/// ended early. Switching it off in a `defer` registered before it is switched on means no walk can
/// strand it, however it ends — even an `enable()` that throws after the service came up. A
/// `disable()` that fails is recorded, since every later test would otherwise run under VoiceOver.
///
/// What it exposes is the utterance for each element in turn, which is enough to assert navigation
/// order and what is said. It cannot expose which *voice* said it — ``XCUIVoiceOverService/Output``
/// carries `utterance` and nothing else — so "the Hanzi is read in a Chinese voice" is not
/// assertable here and stays a manual check.
enum VoiceOverSession {
  /// Switches VoiceOver on, moves it forward `stops` times from wherever it lands, switches it off,
  /// and returns what it said at each stop.
  static func walk(stops: Int) throws -> [String] {
    let service = XCUIDevice.shared.voiceOverService
    defer { switchOff(service) }
    try service.enable()
    return try (0..<stops).map { _ in try service.moveForward().utterance }
  }

  private static func switchOff(_ service: XCUIVoiceOverService) {
    do {
      try service.disable()
    } catch {
      Issue.record(error, "VoiceOver is switched off after the walk.")
    }
  }
}
