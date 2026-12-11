import 'dart:async';

import 'package:flutter/material.dart';

import 'views/barang.dart';
import 'views/peminjaman.dart';
import 'views/peta.dart';
import 'views/akun.dart';
import 'widgets/common.dart';
import 'models/inventaris.dart';

class Navbar extends StatefulWidget {
  const Navbar({super.key});
  @override
  State<Navbar> createState() => _NavbarState();
}

class _NavbarState extends State<Navbar> with WidgetsBindingObserver {
  int tab = 0;
  String? lastFailure;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final failed = SaviScope.of(context).queue
        .where((q) => q['failed'] == 1)
        .lastOrNull;
    final failure = failed == null
        ? null
        : "${failed['id']}/${failed['attempt_count']}";
    if (failure != null && failure != lastFailure) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          toast(
            context,
            'Perubahan gagal dikirim. Lihat Status sinkron untuk rinciannya.',
            bad: true,
          );
        }
      });
    }
    lastFailure = failure;
  }

  static const titles = ['Beranda', 'Barang', 'Peminjaman', 'Profil'];
  static const menu = [
    'Peta lokasi',
    'Pengaturan',
    'Status sinkron',
    'Tentang',
    'Logout',
  ];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(SaviScope.of(context).sync());
    }
  }

  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    return Scaffold(
      appBar: AppBar(
        title: tab == 0
            ? Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      'assets/savi.png',
                      height: 32,
                      width: 32,
                    ),
                  ),
                  const SizedBox(width: 9),
                  const Text(
                    'Savi',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
                  ),
                ],
              )
            : Text(titles[tab]),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Menu lainnya',
            itemBuilder: (_) => [
              for (final item in menu)
                PopupMenuItem(value: item, child: Text(item)),
            ],
            onSelected: (value) async {
              if (value == 'Logout') {
                final agree = await confirm(
                  c,
                  'Keluar dari Savi?',
                  vm.queue.isEmpty
                      ? 'Sesi di perangkat ini akan ditutup.'
                      : 'Ada ${vm.queue.length} perubahan yang belum tersinkron. Perubahan tersebut akan hilang dari perangkat ini.',
                  'Keluar',
                );
                if (agree && c.mounted) await perform(c, vm.logout);
                return;
              }
              final screen = switch (value) {
                'Peta lokasi' => const PetaLokasi(),
                'Pengaturan' => const SettingsPage(),
                'Status sinkron' => const SyncPage(),
                _ => const AboutSavi(),
              };
              await page(c, screen);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (!vm.online ||
              vm.error != null ||
              vm.queue.any((q) => q['failed'] == 1))
            Material(
              color: Theme.of(c).colorScheme.errorContainer,
              child: ListTile(
                dense: true,
                leading: Icon(
                  vm.online ? Icons.sync_problem : Icons.cloud_off_outlined,
                ),
                title: Text(
                  !vm.online
                      ? 'Offline · ${vm.queue.length} menunggu sinkron'
                      : vm.error ?? 'Ada perubahan yang gagal disinkronkan.',
                ),
                onTap: () => page(c, const SyncPage()),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: tab,
              children: [
                Dashboard(onCatalog: () => setState(() => tab = 1)),
                const BarangList(),
                const LoanList(),
                const ProfilePage(),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: tab == 1 && vm.admin
          ? FloatingActionButton.extended(
              onPressed: () => page(c, const BarangForm()),
              label: const Text('Tambah barang'),
              icon: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Barang',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Peminjaman',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class Dashboard extends StatelessWidget {
  final VoidCallback onCatalog;
  const Dashboard({super.key, required this.onCatalog});
  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    final active = vm.loans.where((p) => p['status'] == 'dipinjam').toList()
      ..sort(
        (a, b) => a['tanggal_jatuh_tempo'].compareTo(b['tanggal_jatuh_tempo']),
      );
    final waiting = vm.loans.where((p) => p['status'] == 'menunggu');
    final late = active.where(terlambat);
    final tasks = vm.admin ? [...late, ...waiting] : vm.loans;
    final metrics = vm.admin
        ? [
            ('Total barang', '${vm.barang.length}'),
            ('Menunggu', '${waiting.length}'),
            ('Sedang dipinjam', '${active.length}'),
            ('Terlambat', '${late.length}'),
          ]
        : [
            ('Pinjaman aktif', '${active.length}'),
            ('Menunggu persetujuan', '${waiting.length}'),
          ];
    return RefreshIndicator(
      onRefresh: () => refresh(c),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Text(
            "Halo, ${vm.profile['nama'] ?? 'Anggota'}",
            style: Theme.of(c).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(
            vm.admin ? 'Ringkasan inventaris UKM' : 'Ringkasan pinjaman Anda',
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xff88412f),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vm.admin ? 'Inventaris tersedia' : 'Jatuh tempo terdekat',
                  style: const TextStyle(color: Color(0xffffe9df)),
                ),
                const SizedBox(height: 6),
                Text(
                  vm.admin
                      ? "${vm.barang.fold<int>(0, (n, b) => n + (b['stok_tersedia'] as int))} unit"
                      : active.isEmpty
                      ? 'Belum ada pinjaman'
                      : tanggal(active.first['tanggal_jatuh_tempo']),
                  style: const TextStyle(
                    fontSize: 29,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: onCatalog,
                  icon: const Icon(Icons.inventory_2_outlined),
                  label: const Text('Buka katalog barang'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (c, size) => Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final m in metrics)
                  SizedBox(
                    width: (size.maxWidth - 10) / 2,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.$2,
                              style: Theme.of(c).textTheme.headlineSmall,
                            ),
                            Text(m.$1),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Section(vm.admin ? 'Perlu tindakan' : 'Pinjaman saya'),
          if (tasks.isEmpty)
            EmptyState(
              vm.admin
                  ? 'Semua pengajuan sudah ditangani.'
                  : 'Belum ada pengajuan pinjaman.',
              icon: Icons.assignment_turned_in_outlined,
            )
          else
            for (final p in tasks.take(8))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: LoanTile(p),
              ),
          Text(
            vm.lastSync == null
                ? 'Menunggu sinkron pertama'
                : 'Terakhir sinkron · ${tanggal(vm.lastSync, time: true)}',
            style: Theme.of(c).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
