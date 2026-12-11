import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:uas_ammar_ayyis/services/notification_service.dart';

void main() {
  final p = {
    'uuid': 'fa481541-9149-4595-b120-11701a641b4b',
    'peminjam_id': 'p',
    'status': 'dipinjam',
    'tanggal_jatuh_tempo': '2026-12-20',
    'nama_barang': 'HT',
  };
  test('H-1 dan H+1 terjadwal pada jam pilihan, dengan ID stabil', () {
    final now = tz.TZDateTime.utc(2026, 12, 18);
    final result = reminders([p], 'p', 8, 15, now);
    expect(result.map((e) => e.at.day), [19, 21]);
    expect(result.map((e) => e.at.hour), [8, 8]);
    expect(result.map((e) => e.at.minute), [15, 15]);
    expect(result.map((e) => e.id).toSet().length, 2);
    expect(
      reminders([p], 'p', 9, 0, now).map((e) => e.id),
      result.map((e) => e.id),
    );
  });
  test('Pengembalian, akun lain, dan jadwal lampau dikeluarkan', () {
    final now = tz.TZDateTime.utc(2026, 12, 20);
    expect(reminders([p], 'p', 8, 0, now).single.at.day, 21);
    expect(reminders([p], 'admin', 8, 0, now), isEmpty);
    expect(
      reminders(
        [
          {...p, 'status': 'dikembalikan'},
        ],
        'p',
        8,
        0,
        now,
      ),
      isEmpty,
    );
  });
}
