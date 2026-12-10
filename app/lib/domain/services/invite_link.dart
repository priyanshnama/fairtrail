/// Where invite links point. The page there explains how to join and shows the
/// code; the app also accepts the bare code.
const inviteLinkBase = 'https://fairtrail.ganax.app/join/';

final _tokenPattern = RegExp(r'^[0-9a-f]{36}$');

String inviteLink(String token) => '$inviteLinkBase$token';

/// Pulls the invite code out of what a person pasted: the full link, a link
/// with `?token=`, or the bare code. Returns null if it does not look like one.
String? parseInviteToken(String input) {
  final text = input.trim();
  if (text.isEmpty) return null;

  final uri = Uri.tryParse(text);
  final candidates = <String>[
    text,
    if (uri != null) ...[
      ?uri.queryParameters['token'],
      if (uri.pathSegments.isNotEmpty) uri.pathSegments.last,
    ],
  ];
  for (final c in candidates) {
    final lower = c.trim().toLowerCase();
    if (_tokenPattern.hasMatch(lower)) return lower;
  }
  return null;
}
