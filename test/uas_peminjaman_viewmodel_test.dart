import 'package:flutter_test/flutter_test.dart';
import 'package:uas_ammar_ayyis/models/inventaris.dart';

void main() {
  final start = DateTime(2026, 12, 20);
  test('Jumlah, tanggal mulai, dan batas 14 hari', () {
    String? check(int n, int days, {DateTime? today}) => cekPengajuan(
      n,
      2,
      start,
      start.add(Duration(days: days)),
      now: today ?? start,
    );
    expect(check(1, 0), isNull);
    expect(check(2, 14), isNull);
    expect(check(0, 0), isNotNull);
    expect(check(3, 0), isNotNull);
    expect(check(1, 15), isNotNull);
    expect(check(1, -1), isNotNull);
    expect(check(1, 0, today: DateTime(2026, 12, 21)), isNotNull);
  });
  test('Hanya pinjaman aktif setelah hari jatuh tempo yang terlambat', () {
    final loan = {'status': 'dipinjam', 'tanggal_jatuh_tempo': '2026-12-19'};
    expect(terlambat(loan, start), isTrue);
    expect(terlambat(loan, DateTime(2026, 12, 19, 23)), isFalse);
    expect(terlambat({...loan, 'status': 'dikembalikan'}, start), isFalse);
  });
}
