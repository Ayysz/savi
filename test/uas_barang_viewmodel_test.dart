import 'package:flutter_test/flutter_test.dart';
import 'package:uas_ammar_ayyis/models/inventaris.dart';

void main() {
  test('Nama dan stok barang divalidasi sebelum disimpan', () {
    expect(cekBarang('', 1), isNotNull);
    expect(cekBarang('HT', -1), isNotNull);
    expect(cekBarang('HT', null), isNotNull);
    expect(cekBarang('HT', 0), isNull);
  });
}
