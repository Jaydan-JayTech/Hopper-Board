import 'package:flutter_test/flutter_test.dart';
import 'package:hopper_board/board/room_view.dart';
import 'package:hopper_board/board/stats_reader.dart';
import 'package:hopper_board/board/updater.dart';

// Friday 11 December 2026, 14:32.
final now = DateTime(2026, 12, 11, 14, 32);
const bookings = 'Fri 13:00-14:00 Morning\nFri 15:00-17:00 L3 Media Y2\nMon 10:00-12:00 Creative Media L2';

RoomStatusData room(Map<String, dynamic> extra) => RoomStatusData.fromJson({
      'room': 'Podcast Room',
      'state': 'idle',
      'updated': now.subtract(const Duration(seconds: 5)).toIso8601String(),
      'code': 'GREEN-OWL-89',
      'detail': 'Normal footage · 2 cards · 9 min left',
      'bookings': bookings,
      ...extra,
    })!;

void main() {
  test('free until the next booking', () {
    final v = buildRoomView(room({}), now);
    expect(v.kind, RoomKind.free);
    expect(v.line, 'Until 15:00, then L3 Media Y2');
    expect(v.nextText, '15:00–17:00 L3 Media Y2');
    expect(v.thenText, 'free');
  });

  test('older Hopper with no bookings field is free all day', () {
    final s = RoomStatusData.fromJson({'room': 'Edit Suite', 'state': 'idle', 'updated': now.toIso8601String()})!;
    final v = buildRoomView(s, now);
    expect(v.kind, RoomKind.free);
    expect(v.line, 'All day');
  });

  test('offline after 90 seconds', () {
    final v = buildRoomView(room({'updated': now.subtract(const Duration(minutes: 5)).toIso8601String()}), now);
    expect(v.kind, RoomKind.offline);
  });

  test('copying shows time left but never the code or detail', () {
    final v = buildRoomView(room({'state': 'copying', 'progress': 0.41}), now);
    expect(v.kind, RoomKind.copying);
    expect(v.line, 'about 9 min left');
    expect(v.progress, 0.41);
    expect(v.line.contains('GREEN'), isFalse);
    expect(v.line.contains('Normal footage'), isFalse);
  });

  test('on air beats booked, and stops after 2 hours', () {
    final on = buildRoomView(room({'onAir': true, 'onAirSince': now.subtract(const Duration(minutes: 24)).toIso8601String()}), now);
    expect(on.kind, RoomKind.onAir);
    expect(on.line, 'Recording for 24 min');
    final stuck = buildRoomView(room({'onAir': true, 'onAirSince': now.subtract(const Duration(hours: 3)).toIso8601String()}), now);
    expect(stuck.kind, RoomKind.free);
  });

  test('booked right now', () {
    final at = DateTime(2026, 12, 11, 15, 30);
    final v = buildRoomView(room({'updated': at.toIso8601String()}), at);
    expect(v.kind, RoomKind.booked);
    expect(v.line, 'L3 Media Y2 · 15:00–17:00');
  });

  test('time left only uses time words', () {
    expect(timeLeftFromDetail('Normal footage · 2 cards · 9 min left'), '9 min left');
    expect(timeLeftFromDetail('Podcast · 1 h 5 min left'), '1 h 5 min left');
    expect(timeLeftFromDetail('Sam’s film · left'), isNull);
    expect(timeLeftFromDetail('Jo Smith left'), isNull);
  });

  test('ON AIR rooms go to the front', () {
    final a = buildRoomView(room({'room': 'A'}), now);
    final b = buildRoomView(room({'room': 'B', 'onAir': true}), now);
    expect(corridorOrder([a, b]).first.room, 'B');
  });

  test('versions', () {
    expect(Updater.compareVersions('v1.0.1', '1.0.0'), 1);
    expect(Updater.compareVersions('v1.0.0', '1.0.0'), 0);
    expect(Updater.compareVersions('1.2', '1.10.0'), -1);
  });

  test('sizes and dates', () {
    expect(sizeText(2100000000000), '2.1 TB');
    expect(longDate(now), 'Friday 11 December');
  });
}
