import '../../../core/api/envelope.dart';
import '../../../data/models/live.dart';

/// Parses any live-list payload shape (envelope `{data: [...]}` incl.
/// double-wrapped, DRF `{results}`, or a bare list). Malformed rows are
/// skipped instead of blanking the whole list.
///
/// Kept in a leaf module (no provider/api-client imports) so widgets and
/// tests can use it without dragging the whole app router graph along.
List<BuddyLive> parseLiveList(dynamic raw) {
  final lives = <BuddyLive>[];
  for (final row in dataList(raw)) {
    try {
      lives.add(BuddyLive.fromJson(row));
    } catch (_) {
      continue;
    }
  }
  return lives;
}

/// Test-facing alias for [parseLiveList].
List<BuddyLive> parseLiveListForTest(dynamic raw) => parseLiveList(raw);

BuddyLive parseLiveDetail(dynamic raw) {
  final map = dataMap(raw);
  if (map == null) throw const FormatException('Live detail payload missing');
  return BuddyLive.fromJson(map);
}

/// Test-facing alias for [parseLiveDetail].
BuddyLive parseLiveDetailForTest(dynamic raw) => parseLiveDetail(raw);

/// A saved replay whose URL has not been published yet (Mux processing).
/// While true the card shows a processing chip and its tap stays disabled;
/// the browser notifier polls the detail endpoint until the URL lands.
bool isReplayProcessing(BuddyLive live) =>
    live.status == 'ended' && live.replaySaved && live.replayUrl.isEmpty;
