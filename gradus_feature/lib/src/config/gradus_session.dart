// a host that has no accounts yet mounts the feature under this id. the first
// real account to arrive adopts what was written under it, once
const String anonymousAccountId = 'local';

// asked before every request and never kept, so a rotated token is picked up
typedef GradusIdToken = Future<String> Function({bool forceRefresh});

// the feature never parses, refreshes, persists or judges a token
class GradusSession {
  const GradusSession({
    required this.idToken,
    required this.accountId,
    required this.onSessionExpired,
  });

  final GradusIdToken idToken;

  // storage keys use this, never the token, which must not reach disk
  final String accountId;

  // true means the host has a new session and the request is worth repeating
  final Future<bool> Function() onSessionExpired;

  bool get isPresent => accountId.isNotEmpty;
}

// who draws the app bar and the surface behind the feature. a host that mounts
// it in a tab of its own already has both, and a second set nests
enum GradusChrome { own, host }

enum GradusBackend { sample, remote }

class GradusConfig {
  const GradusConfig({required this.backend, this.baseUri});

  const GradusConfig.sample() : backend = GradusBackend.sample, baseUri = null;

  // only the standalone debug host may opt out of https, and it says so
  GradusConfig.remote({required Uri this.baseUri, bool allowInsecure = false})
    : backend = GradusBackend.remote {
    if (!allowInsecure && baseUri!.scheme != 'https') {
      throw ArgumentError.value(baseUri, 'baseUri', 'must use HTTPS');
    }
  }

  final GradusBackend backend;
  final Uri? baseUri;
}
