typedef Data = Map<String, dynamic>;
const kategoriBarang = [
  'elektronik',
  'perlengkapan_acara',
  'olahraga',
  'sekretariat',
  'lainnya',
];
const kondisiBarang = ['baik', 'rusak_ringan', 'rusak_berat'];
String label(String value) {
  final text = value.replaceAll('_', ' ');
  return text.isEmpty ? '—' : text[0].toUpperCase() + text.substring(1);
}

String dateKey(DateTime date) => date.toIso8601String().substring(0, 10);
DateTime day(DateTime date) => DateTime(date.year, date.month, date.day);
bool terlambat(Data p, [DateTime? now]) =>
    p['status'] == 'dipinjam' &&
    (p['tanggal_jatuh_tempo'] as String).compareTo(
          dateKey(now ?? DateTime.now()),
        ) <
        0;
String? cekPengajuan(
  int jumlah,
  int stok,
  DateTime mulai,
  DateTime tempo, {
  DateTime? now,
}) {
  if (jumlah < 1 || jumlah > stok) return 'Jumlah harus antara 1 dan $stok.';
  if (day(mulai).isBefore(day(now ?? DateTime.now()))) {
    return 'Tanggal pinjam sudah lewat.';
  }
  if (tempo.isBefore(mulai) ||
      day(tempo).isAfter(DateTime(mulai.year, mulai.month, mulai.day + 14))) {
    return 'Masa pinjam maksimal 14 hari sejak tanggal pinjam.';
  }
  return null;
}

String? cekBarang(String nama, int? stok) {
  if (nama.trim().isEmpty) return 'Isi nama barang.';
  if (stok == null || stok < 0) {
    return 'Stok harus berupa bilangan bulat minimal 0.';
  }
  return null;
}

class SaviException implements Exception {
  final String message;
  const SaviException(this.message);
  @override
  String toString() => message;
}
