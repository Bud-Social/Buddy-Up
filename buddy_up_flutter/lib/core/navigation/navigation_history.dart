import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bounded record of the locations the user has visited, oldest first.
///
/// Why this exists: tab destinations are reached with `context.go`, which
/// replaces the navigation stack, so at a tab root the router has nothing
/// to pop and Android back exits the app. This keeps just the *paths*
/// (never widgets or screen state — nothing extra stays alive) so back at
/// a tab root can return to the previously visited page, starting from
/// Home (`/feed`).
///
/// The list is capped at [maxEntries] and persisted as a small string list,
/// so the trail even survives an app restart without costing memory: at
/// most twenty short strings, ever.
///
/// Recording `/a → /b → /a` truncates back to the existing `/a` rather
/// than appending a duplicate, mirroring how a natural back-stack pop
/// behaves when the user returns to an earlier page.
class NavigationHistory {
  NavigationHistory({
    this.maxEntries = 20,
    Future<void> Function(List<String> locations)? onChanged,
  }) : _onChanged = onChanged;

  /// Upper bound on retained locations. Twenty short paths is a few
  /// hundred bytes — deliberately far below anything that could strain
  /// device memory, while still covering a realistic browsing session.
  final int maxEntries;

  final Future<void> Function(List<String> locations)? _onChanged;
  final List<String> _locations = [];
  bool _persistLoaded = false;

  static const _prefsKey = 'nav_history_v1';

  /// Locations in visit order (oldest first), last is where the user is.
  List<String> get locations => List.unmodifiable(_locations);

  /// Strips any query/fragment and trailing slash so `/feed?tab=x` and
  /// `/feed/` are the same entry as `/feed`.
  static String normalize(String location) {
    final path = Uri.tryParse(location)?.path ?? location;
    if (path.length > 1 && path.endsWith('/')) {
      return path.substring(0, path.length - 1);
    }
    return path;
  }

  /// Auth/verification flows have no business on a back trail: returning
  /// to a login or OTP screen via back would be wrong (and some carry
  /// query tokens we never persist).
  static bool isRecordable(String location) {
    final path = normalize(location);
    if (!path.startsWith('/')) return false;
    const sensitivePrefixes = <String>[
      '/login',
      '/signup',
      '/verify-registration-otp',
      '/verify-age',
      '/forgot-password',
      '/reset-password',
      '/totp-setup',
      '/totp-challenge',
      '/staff-invite/',
      '/onboarding',
    ];
    for (final prefix in sensitivePrefixes) {
      if (path == prefix || path.startsWith(prefix)) return false;
    }
    return true;
  }

  /// Records a visit to [location]. Revisiting an earlier page truncates
  /// everything after it (the user effectively went back to it).
  void record(String location) {
    if (!isRecordable(location)) return;
    final path = normalize(location);
    final existing = _locations.lastIndexOf(path);
    if (existing >= 0) {
      if (existing != _locations.length - 1) {
        _locations.removeRange(existing + 1, _locations.length);
        _persist();
      }
      return;
    }
    _locations.add(path);
    while (_locations.length > maxEntries) {
      _locations.removeAt(0);
    }
    _persist();
  }

  /// The page back should land on from [location], or null when
  /// [location] is the oldest recorded stop (back may exit there).
  String? previousOf(String location) {
    final path = normalize(location);
    final index = _locations.lastIndexOf(path);
    if (index <= 0) return null;
    return _locations[index - 1];
  }

  void clear() {
    if (_locations.isEmpty) return;
    _locations.clear();
    _persist();
  }

  /// Restores the persisted trail. Fire-and-forget: navigation recorded
  /// before the read lands is replaced only when a non-empty saved trail
  /// exists, so a fresh install keeps its in-memory `['/feed']`.
  Future<void> loadPersisted() async {
    if (_persistLoaded || _onChanged != null) return;
    _persistLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(_prefsKey);
      if (stored == null || stored.isEmpty) return;
      final restored = stored
          .where(isRecordable)
          .map(normalize)
          .toList(growable: false);
      if (restored.isEmpty) return;
      _locations
        ..clear()
        ..addAll(
          restored.length > maxEntries
              ? restored.sublist(restored.length - maxEntries)
              : restored,
        );
    } catch (_) {
      // Persistence is best-effort; the in-memory trail still works.
    }
  }

  void _persist() {
    final snapshot = List<String>.unmodifiable(_locations);
    final onChanged = _onChanged;
    if (onChanged != null) {
      unawaited(onChanged(snapshot));
      return;
    }
    unawaited(_persistToPrefs(snapshot));
  }

  static Future<void> _persistToPrefs(List<String> locations) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, locations);
    } catch (_) {
      // Best-effort only.
    }
  }
}

/// Intercepts system back at the app shell *only* when go_router itself
/// has nowhere to pop (a tab root reached via `context.go`). Pushed pages
/// keep their natural pop behaviour, and screens with their own
/// `PopScope` guards (create-gym, live room) are only reachable as pushed
/// pages — where `canPop` is true and this scope stands aside.
class NavigationBackScope extends StatelessWidget {
  final NavigationHistory history;
  final Widget child;

  const NavigationBackScope({
    super.key,
    required this.history,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    final router = GoRouter.of(context);
    final hasPrevious = history.previousOf(location) != null;
    return PopScope(
      // Allow the pop when the router can pop internally (pushed pages,
      // inner guards) or when there is no earlier page to return to
      // (Home root: back exits, as users expect).
      canPop: router.canPop() || !hasPrevious,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final currentRouter = GoRouter.of(context);
        if (currentRouter.canPop()) return;
        final target = history.previousOf(location);
        if (target != null) currentRouter.go(target);
      },
      child: child,
    );
  }
}
