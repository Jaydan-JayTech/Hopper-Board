import '../room.dart';
import 'stats_reader.dart';

/// What a room is doing, in the order of the brief.
enum RoomKind { onAir, copying, inUse, booked, free, offline }

/// Everything a tile or door screen needs to show for one room.
/// Built only from privacy-safe parts: state, times, progress and the
/// course labels from the room's bookings. Never shoot codes or titles.
class RoomView {
  RoomView({
    required this.room,
    required this.kind,
    required this.line,
    this.progress,
    this.onAirSince,
    this.timeLeft,
    this.until,
    this.bookingLabel,
    this.nextText,
    this.thenText,
    this.freeFrom,
  });

  final String room;
  final RoomKind kind;

  /// Small line under the word on a corridor tile.
  final String line;

  /// 0–1 while copying (only when copying progress is turned on).
  final double? progress;
  final DateTime? onAirSince;

  /// "9 min left" (copying).
  final String? timeLeft;

  /// End of the booking happening now, or start of the next one when free ("15:00").
  final String? until;

  /// Course or project of the booking happening now.
  final String? bookingLabel;

  /// Door screen: "15:00–17:00 L3 Media Y2" and what comes after it.
  final String? nextText;
  final String? thenText;

  /// ON AIR door: when the room is free again ("15:00").
  final String? freeFrom;
}

/// How long a room can go without writing its file before it shows Offline.
const offlineAfter = Duration(seconds: 90);

/// Hopper switches ON AIR off after 2 hours. Board doesn't trust a stuck flag
/// for longer than that either.
const onAirLimit = Duration(hours: 2);

String hm(int mins) => '${(mins ~/ 60).toString().padLeft(2, '0')}:${(mins % 60).toString().padLeft(2, '0')}';

String _range(RoomBooking b) => '${hm(b.startMin)}–${hm(b.endMin)}';

String _withLabel(String head, String label) => label.isEmpty ? head : '$head $label';

/// Builds the view for one room at [now].
RoomView buildRoomView(
  RoomStatusData s,
  DateTime now, {
  bool showProgress = true,
  bool showBookings = true,
}) {
  final mins = now.hour * 60 + now.minute;
  final today = showBookings && s.bookings != null
      ? (parseBookings(s.bookings!).where((b) => b.weekday == now.weekday).toList()..sort((a, b) => a.startMin.compareTo(b.startMin)))
      : <RoomBooking>[];
  final current = today.where((b) => mins >= b.startMin && mins < b.endMin).firstOrNull;
  final next = today.where((b) => b.startMin > mins).firstOrNull;

  // When the room is free again after the booking happening now
  // (back-to-back bookings run on).
  String? freeAgain() {
    if (current == null) return null;
    var end = current.endMin;
    for (final b in today) {
      if (b.startMin <= end && b.endMin > end) end = b.endMin;
    }
    return hm(end);
  }

  String? nextText, thenText;
  if (next != null) {
    nextText = _withLabel(_range(next), next.label);
    final after = today.where((b) => b.startMin >= next.endMin).firstOrNull;
    thenText = after == null
        ? 'free'
        : after.startMin == next.endMin
            ? _withLabel(_range(after), after.label)
            : 'free until ${hm(after.startMin)}';
  }

  final age = now.difference(s.updated);
  if (age > offlineAfter) {
    return RoomView(
      room: s.room,
      kind: RoomKind.offline,
      line: 'Not heard from ${_ago(age)}',
      nextText: nextText,
      thenText: thenText,
    );
  }

  final copying = s.state == 'copying';
  final since = s.onAirSince;
  final onAirValid = s.onAir && !copying && (since == null || now.difference(since) < onAirLimit);
  if (onAirValid) {
    final m = since == null ? null : now.difference(since).inMinutes;
    return RoomView(
      room: s.room,
      kind: RoomKind.onAir,
      line: m == null
          ? 'Recording now'
          : m < 1
              ? 'Recording just started'
              : 'Recording for ${_mins(m)}',
      onAirSince: since,
      bookingLabel: current?.label,
      freeFrom: freeAgain(),
      nextText: nextText,
      thenText: thenText,
    );
  }

  if (copying && showProgress) {
    final left = timeLeftFromDetail(s.detail);
    final label = current?.label ?? '';
    final leftText = left == null ? null : (left.startsWith('less') ? left : 'about $left');
    return RoomView(
      room: s.room,
      kind: RoomKind.copying,
      line: [if (label.isNotEmpty) label, leftText ?? 'Copying footage'].join(' · '),
      progress: s.progress,
      timeLeft: left,
      until: freeAgain(),
      bookingLabel: current?.label,
      nextText: nextText,
      thenText: thenText,
    );
  }

  if (copying || s.state == 'in use' || s.state == 'finished') {
    final label = current?.label ?? '';
    return RoomView(
      room: s.room,
      kind: RoomKind.inUse,
      line: current == null ? 'Someone’s using it' : [if (label.isNotEmpty) label, 'until ${freeAgain()}'].join(' · '),
      until: freeAgain(),
      bookingLabel: current?.label,
      nextText: nextText,
      thenText: thenText,
    );
  }

  if (current != null) {
    return RoomView(
      room: s.room,
      kind: RoomKind.booked,
      line: [if (current.label.isNotEmpty) current.label, _range(current)].join(' · '),
      until: freeAgain(),
      bookingLabel: current.label,
      nextText: nextText,
      thenText: thenText,
    );
  }

  final String line;
  if (!showBookings) {
    line = 'Come in';
  } else if (next != null) {
    line = next.label.isEmpty ? 'Until ${hm(next.startMin)}' : 'Until ${hm(next.startMin)}, then ${next.label}';
  } else {
    line = today.isEmpty ? 'All day' : 'Rest of the day';
  }
  return RoomView(
    room: s.room,
    kind: RoomKind.free,
    line: line,
    until: next == null ? null : hm(next.startMin),
    nextText: nextText,
    thenText: thenText,
  );
}

String _mins(int m) {
  if (m < 60) return '$m min';
  final h = m ~/ 60, r = m % 60;
  return r == 0 ? '$h h' : '$h h $r min';
}

String _ago(Duration d) {
  if (d.inMinutes < 2) return 'for a minute';
  if (d.inMinutes < 60) return 'for ${d.inMinutes} min';
  if (d.inHours < 24) return d.inHours == 1 ? 'for an hour' : 'for ${d.inHours} hours';
  return d.inDays == 1 ? 'since yesterday' : 'for ${d.inDays} days';
}

/// "24:13" or "1:05:09" for the ON AIR door timer.
String recordingClock(DateTime since, DateTime now) {
  var s = now.difference(since).inSeconds;
  if (s < 0) s = 0;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
}

/// Corridor order: ON AIR rooms jump to the front, the rest keep their order.
List<RoomView> corridorOrder(List<RoomView> rooms) => [
      ...rooms.where((r) => r.kind == RoomKind.onAir),
      ...rooms.where((r) => r.kind != RoomKind.onAir),
    ];

/// "2.1 TB", "640 GB".
String sizeText(int bytes) {
  const units = ['bytes', 'KB', 'MB', 'GB', 'TB', 'PB'];
  var v = bytes.toDouble();
  var i = 0;
  while (v >= 1000 && i < units.length - 1) {
    v /= 1000;
    i++;
  }
  if (i == 0) return '$bytes bytes';
  return '${v >= 100 ? v.round() : v.toStringAsFixed(1)} ${units[i]}';
}

const _dayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "Friday 12 December".
String longDate(DateTime d) => '${_dayNames[d.weekday - 1]} ${d.day} ${_monthNames[d.month - 1]}';

/// "14:32".
String clockText(DateTime d) => hm(d.hour * 60 + d.minute);
