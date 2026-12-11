import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uas_ammar_ayyis/main.dart';
import 'package:uas_ammar_ayyis/services/notification_service.dart';
import 'package:uas_ammar_ayyis/viewmodels/savi_viewmodel.dart';

void main() {
  late SaviViewModel vm;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('id');
    vm = SaviViewModel(
      null,
      await SharedPreferences.getInstance(),
      NotificationService(),
    );
  });
  testWidgets('Login dan register memvalidasi isian kosong', (tester) async {
    await tester.pumpWidget(SaviApp(vm));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan alamat email yang valid.'), findsOneWidget);
    await tester.tap(find.text('Belum punya akun? Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('Nama lengkap'), findsOneWidget);
  });
  testWidgets('Empat tab, lima menu, banner offline dan konfirmasi hapus', (
    t,
  ) async {
    vm.uid = 'user';
    vm.profile = {'nama': 'Ammar', 'role': 'admin', 'nim': '001'};
    vm.online = false;
    vm.barang = [
      {
        'uuid': 'a',
        'nama': 'Radio',
        'kategori': 'elektronik',
        'kondisi': 'baik',
        'stok_tersedia': 2,
        'stok_total': 3,
        'sync_status': 'synced',
      },
    ];
    await t.pumpWidget(SaviApp(vm));
    await t.pumpAndSettle();
    expect(find.textContaining('Offline ·'), findsOneWidget);
    await t.tap(find.byTooltip('Menu lainnya'));
    await t.pumpAndSettle();
    for (final name in [
      'Peta lokasi',
      'Pengaturan',
      'Status sinkron',
      'Tentang',
      'Logout',
    ]) {
      expect(find.text(name), findsOneWidget);
    }
    await t.tapAt(const Offset(8, 300));
    await t.pumpAndSettle();
    for (final tab in ['Peminjaman', 'Profil', 'Barang']) {
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(tab),
        ),
      );
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Radio'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Hapus barang'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await t.tap(find.text('Kembali'));
    await t.pumpAndSettle();
    expect(vm.barang.length, 1);
  });
}
