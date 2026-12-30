// SPDX-License-Identifier: GPL-3.0-only

/// Injectable mock microphone permission.
///
/// Default is granted, so the cafe opening keeps the current launch screen.
/// This is not a system permission request and does not open a microphone.
class MockMicPermission {
  const MockMicPermission({this.granted = true});

  /// No microphone permission. Voice hold is disabled; typing stays available.
  const MockMicPermission.denied() : granted = false;

  final bool granted;
}

/// Placeholder shown when [MockMicPermission.granted] is false.
/// The product copy is not decided yet; this text is marked as mock.
const kMockMicDeniedNote = 'mock：没有麦克风权限，已自动退回打字。';
