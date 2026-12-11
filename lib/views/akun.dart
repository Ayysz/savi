import 'package:flutter/material.dart';

import '../models/inventaris.dart';
import '../widgets/common.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    final profile = vm.profile;
    final name = profile['nama'] as String? ?? 'Anggota';
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w.characters.first.toUpperCase())
        .join();
    final mine = vm.loans.where((p) => p['peminjam_id'] == vm.uid);
    return SheetBody([
      Center(
        child: CircleAvatar(
          radius: 36,
          child: Text(initials, style: Theme.of(c).textTheme.headlineSmall),
        ),
      ),
      const SizedBox(height: 12),
      Center(child: Text(name, style: Theme.of(c).textTheme.headlineSmall)),
      Center(child: Text(label(profile['role'] ?? 'peminjam'))),
      const Section('Identitas anggota'),
      Card(
        child: Column(
          children: [
            ListTile(
              title: Text(profile['nim'] ?? '—'),
              subtitle: const Text('NIM / nomor anggota'),
            ),
            ListTile(title: Text(vm.email), subtitle: const Text('Email')),
          ],
        ),
      ),
      const Section('Peminjaman saya'),
      Text(
        "${mine.where((p) => p['status'] == 'dipinjam').length} sedang dipinjam · ${mine.length} total pinjaman",
      ),
      const SizedBox(height: 18),
      OutlinedButton.icon(
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Ubah profil'),
        onPressed: () async {
          String nama = name, nim = profile['nim'] ?? '';
          final form = GlobalKey<FormState>();
          final result = await showDialog<bool>(
            context: c,
            builder: (d) => AlertDialog(
              title: const Text('Ubah profil'),
              content: Form(
                key: form,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      field('Nama', (v) => nama = v.trim(), initial: nama),
                      field(
                        'NIM / nomor anggota',
                        (v) => nim = v.trim(),
                        initial: nim,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(d),
                  child: const Text('Kembali'),
                ),
                FilledButton(
                  onPressed: () {
                    if (form.currentState!.validate()) Navigator.pop(d, true);
                  },
                  child: const Text('Simpan'),
                ),
              ],
            ),
          );
          if (result == true && c.mounted) {
            await perform(
              c,
              () => vm.save('profiles', vm.uid!, 'update', {
                'nama': nama,
                'nim': nim,
              }),
              done: 'Profil disimpan.',
            );
          }
        },
      ),
    ]);
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: SheetBody([
        const Section('Tampilan'),
        DropdownButtonFormField<ThemeMode>(
          initialValue: vm.theme,
          decoration: const InputDecoration(labelText: 'Tema'),
          items: [
            for (final m in ThemeMode.values)
              DropdownMenuItem(
                value: m,
                child: Text(switch (m) {
                  ThemeMode.system => 'Ikuti sistem',
                  ThemeMode.light => 'Terang',
                  ThemeMode.dark => 'Gelap',
                }),
              ),
          ],
          onChanged: (m) => perform(c, () => vm.settings(mode: m)),
        ),
        const Section('Pengingat'),
        SwitchListTile(
          value: vm.reminder,
          title: const Text('Pengingat jatuh tempo'),
          subtitle: const Text('Satu hari sebelum dan sesudah jatuh tempo.'),
          onChanged: (v) => perform(c, () => vm.settings(enabled: v)),
        ),
        ListTile(
          enabled: vm.reminder,
          title: const Text('Jam pengingat'),
          trailing: Text(TimeOfDay(hour: vm.hour, minute: vm.minute).format(c)),
          onTap: () async {
            final time = await showTimePicker(
              context: c,
              initialTime: TimeOfDay(hour: vm.hour, minute: vm.minute),
            );
            if (time != null && c.mounted) {
              await perform(c, () => vm.settings(time: time));
            }
          },
        ),
        const Section('Data perangkat'),
        ListTile(
          leading: const Icon(Icons.sync),
          title: const Text('Sinkron sekarang'),
          onTap: () => page(c, const SyncPage(auto: true)),
        ),
        ListTile(
          leading: const Icon(Icons.image_outlined),
          title: const Text('Hapus cache foto'),
          subtitle: const Text('Foto unduhan akan diambil lagi saat dibuka.'),
          onTap: () => perform(
            c,
            () => vm.media!.clearCache(),
            done: 'Cache foto dihapus.',
          ),
        ),
      ]),
    );
  }
}

class SyncPage extends StatefulWidget {
  final bool auto;
  const SyncPage({super.key, this.auto = false});
  @override
  State<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends State<SyncPage> {
  @override
  void initState() {
    super.initState();
    if (widget.auto) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) SaviScope.of(context).sync(retry: true);
      });
    }
  }

  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    return Scaffold(
      appBar: AppBar(title: const Text('Status sinkron')),
      body: SheetBody([
        ListTile(
          leading: Icon(
            vm.online ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
          ),
          title: Text(
            vm.syncing
                ? 'Sedang menyinkronkan'
                : vm.online
                ? 'Terhubung'
                : 'Offline',
          ),
          subtitle: Text(
            'Terakhir sinkron · ${tanggal(vm.lastSync, time: true)}',
          ),
        ),
        if (vm.error != null) Text(vm.error!),
        const SizedBox(height: 12),
        SubmitButton('Coba lagi', () async {
          await vm.sync(retry: true);
          if (!c.mounted) return;
          if (!vm.online ||
              vm.error != null ||
              vm.queue.any((q) => q['failed'] == 1)) {
            toast(
              c,
              vm.error ??
                  (vm.online
                      ? 'Ada perubahan yang ditolak server.'
                      : 'Kamu sedang offline.'),
              bad: true,
            );
          } else {
            toast(c, 'Sinkronisasi selesai.', success: true);
          }
        }, icon: Icons.sync),
        Section('Antrean (${vm.queue.length})'),
        if (vm.queue.isEmpty)
          const EmptyState(
            'Semua perubahan sudah terkirim.',
            icon: Icons.cloud_done_outlined,
          ),
        for (final q in vm.queue)
          Card(
            child: ListTile(
              title: Text(
                "${label(q['entity'])} · ${switch (q['operation']) {
                  'insert' => 'Tambah',
                  'delete' => 'Hapus',
                  _ => 'Ubah',
                }}",
              ),
              subtitle: Text(
                "${q['attempt_count']} percobaan${q['last_error'] == null ? '' : '\n${q['last_error']}'}",
              ),
              trailing: IconButton(
                tooltip: 'Buang perubahan',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (await confirm(
                        c,
                        'Buang perubahan?',
                        'Semua perubahan lokal untuk data ini akan dibuang.',
                        'Buang',
                      ) &&
                      c.mounted) {
                    await perform(c, () => vm.discard(q));
                  }
                },
              ),
            ),
          ),
      ]),
    );
  }
}

class AboutSavi extends StatelessWidget {
  const AboutSavi({super.key});
  @override
  Widget build(BuildContext c) {
    const nim = String.fromEnvironment('AUTHOR_NIM');
    return Scaffold(
      appBar: AppBar(title: const Text('Tentang')),
      body: SheetBody([
        Align(
          alignment: Alignment.centerLeft,
          child: Image.asset('assets/savi.png', height: 80),
        ),
        const Section('Savi · Save Inventory'),
        const Text('Aplikasi peminjaman inventaris UKM. Versi 1.0.0.'),
        const Section('Pembuat'),
        const Text('Ammar Ayyis'),
        if (nim.isNotEmpty) const Text('NIM $nim'),
        const Text('Sistem Informasi · Universitas Pamulang'),
        const Section('Peta dan alamat'),
        const Text(
          '© OpenStreetMap contributors. Alamat lokasi dari Nominatim.',
        ),
      ]),
    );
  }
}
