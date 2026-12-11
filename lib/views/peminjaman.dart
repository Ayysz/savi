import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart';

import '../models/inventaris.dart';
import '../widgets/common.dart';
import '../services/media_service.dart';
import 'peta.dart';

class LoanTile extends StatelessWidget {
  final Data p;
  const LoanTile(this.p, {super.key});
  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    final stock =
        vm.barang
            .where((b) => b['uuid'] == p['barang_id'])
            .firstOrNull?['stok_tersedia'] ??
        0;
    return Card(
      child: ListTile(
        title: Text(
          "${p['nama_barang']} ×${p['jumlah']}",
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "${p['peminjam_nama']} · ${tanggal(p['tanggal_jatuh_tempo'])}",
            ),
            Wrap(
              spacing: 6,
              children: [
                Status(terlambat(p) ? 'terlambat' : p['status']),
                if (vm.admin &&
                    p['status'] == 'menunggu' &&
                    p['jumlah'] > stock)
                  const Status('stok_kurang'),
              ],
            ),
            if (p['sync_status'] != 'synced')
              Text(
                p['sync_status'] == 'failed'
                    ? 'Sinkron gagal'
                    : 'Menunggu sinkron',
              ),
          ],
        ),
        onTap: () => page(c, LoanDetail(p['uuid'])),
      ),
    );
  }
}

class LoanList extends StatefulWidget {
  const LoanList({super.key});
  @override
  State<LoanList> createState() => _LoanListState();
}

class _LoanListState extends State<LoanList> {
  int index = 0;
  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    final list = vm.loans
        .where(
          (p) => switch (index) {
            0 => p['status'] == 'menunggu',
            1 => p['status'] == 'dipinjam',
            _ => !['dipinjam', 'menunggu'].contains(p['status']),
          },
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('Menunggu')),
              ButtonSegment(value: 1, label: Text('Aktif')),
              ButtonSegment(value: 2, label: Text('Riwayat')),
            ],
            selected: {index},
            onSelectionChanged: (v) => setState(() => index = v.first),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => refresh(c),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: list.isEmpty ? 1 : list.length,
              separatorBuilder: (_, i) => const SizedBox(height: 8),
              itemBuilder: (_, i) => list.isEmpty
                  ? const EmptyState(
                      'Belum ada peminjaman dalam daftar ini.',
                      icon: Icons.event_note_outlined,
                    )
                  : LoanTile(list[i]),
            ),
          ),
        ),
      ],
    );
  }
}

class PinjamForm extends StatefulWidget {
  final Data item;
  const PinjamForm(this.item, {super.key});
  @override
  State<PinjamForm> createState() => _PinjamFormState();
}

class _PinjamFormState extends State<PinjamForm> {
  final form = GlobalKey<FormState>();
  final address = TextEditingController();
  DateTime start = day(DateTime.now()),
      due = day(DateTime.now()).add(const Duration(days: 1));
  int? amount = 1;
  String purpose = '';
  LatLng? point;
  @override
  void dispose() {
    address.dispose();
    super.dispose();
  }

  Future<void> chooseDate(bool first) async {
    final limit = DateTime(start.year, start.month, start.day + 14);
    final v = await showDatePicker(
      context: context,
      initialDate: first ? start : due,
      firstDate: first ? day(DateTime.now()) : start,
      lastDate: first ? DateTime(DateTime.now().year + 5) : limit,
    );
    if (v == null || !mounted) return;
    setState(() {
      if (first) {
        start = v;
        if (due.isBefore(v) || due.difference(v).inDays > 14) due = v;
      } else {
        due = v;
      }
    });
  }

  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    return Scaffold(
      appBar: AppBar(title: const Text('Ajukan pinjam')),
      body: Form(
        key: form,
        child: SheetBody([
          Text(widget.item['nama'], style: Theme.of(c).textTheme.headlineSmall),
          Text("${widget.item['stok_tersedia']} unit tersedia"),
          const SizedBox(height: 20),
          field(
            'Jumlah',
            (v) => amount = int.tryParse(v),
            initial: '1',
            keyboard: TextInputType.number,
          ),
          ListTile(
            leading: const Icon(Icons.event_outlined),
            title: const Text('Tanggal pinjam'),
            subtitle: Text(tanggal(dateKey(start))),
            onTap: () => chooseDate(true),
          ),
          ListTile(
            leading: const Icon(Icons.event_available_outlined),
            title: const Text('Jatuh tempo'),
            subtitle: Text(tanggal(dateKey(due))),
            onTap: () => chooseDate(false),
          ),
          field('Keperluan', (v) => purpose = v.trim(), lines: 2),
          OutlinedButton.icon(
            onPressed: () async {
              final selected = await page<LatLng>(c, PilihLokasi(point));
              if (selected == null || !mounted) return;
              setState(() => point = selected);
              if (vm.online) {
                try {
                  final place = await LocationService.address(selected);
                  if (mounted && place != null && point == selected) {
                    address.text = place;
                  }
                } catch (_) {
                  /* Alamat tetap dapat diisi manual. */
                }
              }
            },
            icon: const Icon(Icons.pin_drop_outlined),
            label: Text(
              point == null ? 'Tentukan lokasi pemakaian' : coordinates(point!),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: address,
            decoration: const InputDecoration(labelText: 'Alamat pemakaian'),
            maxLines: 2,
          ),
          const SizedBox(height: 18),
          SubmitButton('Kirim pengajuan', () async {
            if (!form.currentState!.validate()) return;
            if (point == null) {
              throw const SaviException('Tentukan lokasi pemakaian.');
            }
            final item = vm.barang
                .where((b) => b['uuid'] == widget.item['uuid'])
                .firstOrNull;
            if (item == null) {
              throw const SaviException('Barang sudah dihapus.');
            }
            await vm.request(item, {
              'jumlah': amount ?? 0,
              'tanggal_pinjam': dateKey(start),
              'tanggal_jatuh_tempo': dateKey(due),
              'keperluan': purpose,
              'latitude': point!.latitude,
              'longitude': point!.longitude,
              'alamat_pemakaian': address.text.trim(),
            });
            if (c.mounted) {
              toast(c, 'Pengajuan disimpan.', success: true);
              Navigator.pop(c);
            }
          }),
        ]),
      ),
    );
  }
}

class LoanDetail extends StatelessWidget {
  final String id;
  const LoanDetail(this.id, {super.key});
  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    final p = vm.loans.where((r) => r['uuid'] == id).firstOrNull;
    if (p == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState('Peminjaman tidak tersedia.'),
      );
    }
    final pos = p['latitude'] == null
        ? null
        : LatLng(p['latitude'], p['longitude']);
    return Scaffold(
      appBar: AppBar(title: const Text('Detail peminjaman')),
      body: SheetBody([
        Text(
          "${p['nama_barang']} ×${p['jumlah']}",
          style: Theme.of(c).textTheme.headlineSmall,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Status(terlambat(p) ? 'terlambat' : p['status']),
        ),
        Text("Peminjam · ${p['peminjam_nama']}"),
        Text(
          "${tanggal(p['tanggal_pinjam'])} sampai ${tanggal(p['tanggal_jatuh_tempo'])}",
        ),
        const Section('Keperluan'),
        Text(p['keperluan'] ?? '—'),
        const Section('Lokasi pemakaian'),
        if (pos != null && vm.online)
          SizedBox(
            height: 165,
            child: SaviMap(pos, [
              Marker(
                point: pos,
                child: const Icon(Icons.location_pin, color: Colors.red),
              ),
            ]),
          ),
        if (pos != null) Text(coordinates(pos)),
        Text(p['alamat_pemakaian'] ?? ''),
        const Section('Perjalanan pinjaman'),
        ListTile(
          leading: const Icon(Icons.schedule),
          title: const Text('Pengajuan dibuat'),
          subtitle: Text(tanggal(p['created_at'], time: true)),
        ),
        if (p['status'] == 'dikembalikan')
          const ListTile(
            leading: Icon(Icons.inventory_2_outlined),
            title: Text('Dipinjam'),
          ),
        if (p['status'] != 'menunggu')
          ListTile(
            leading: const Icon(Icons.check_circle_outline),
            title: Text(label(p['status'])),
            subtitle: Text(
              tanggal(p['tanggal_kembali'] ?? p['updated_at'], time: true),
            ),
          ),
        if (p['alasan_tolak'] != null)
          Text("Alasan penolakan · ${p['alasan_tolak']}"),
        if (p['kondisi_kembali'] != null) ...[
          Section('Kondisi kembali · ${label(p['kondisi_kembali'])}'),
          Text(p['catatan_kembali'] ?? ''),
          Photo(
            condition: true,
            object: p['foto_kondisi_url'],
            height: 155,
            width: double.infinity,
          ),
        ],
        if (vm.admin && p['status'] == 'menunggu') ...[
          SubmitButton('Setujui pengajuan', () async {
            await vm.process('setujui', id);
            if (c.mounted) toast(c, 'Pengajuan disetujui.', success: true);
          }),
          TextButton(
            onPressed: () async {
              if (!vm.online) {
                toast(c, 'Butuh koneksi internet.', bad: true);
                return;
              }
              String reason = '';
              final value = await showDialog<String>(
                context: c,
                builder: (d) => AlertDialog(
                  title: const Text('Tolak pengajuan?'),
                  content: TextField(
                    decoration: const InputDecoration(
                      labelText: 'Alasan (opsional)',
                    ),
                    onChanged: (v) => reason = v,
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(d),
                      child: const Text('Kembali'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(d, reason),
                      child: const Text('Tolak'),
                    ),
                  ],
                ),
              );
              if (value != null && c.mounted) {
                await perform(
                  c,
                  () => vm.process('tolak', id, reason: value),
                  done: 'Pengajuan ditolak.',
                );
              }
            },
            child: const Text('Tolak pengajuan'),
          ),
        ],
        if (vm.admin && p['status'] == 'dipinjam')
          FilledButton(
            onPressed: () {
              if (vm.online) {
                page(c, ReturnForm(id));
              } else {
                toast(c, 'Butuh koneksi internet.', bad: true);
              }
            },
            child: const Text('Catat pengembalian'),
          ),
        if (p['peminjam_id'] == vm.uid && p['status'] == 'menunggu')
          TextButton(
            onPressed: () async {
              if (await confirm(
                    c,
                    'Batalkan pengajuan?',
                    'Pengajuan ini akan dibatalkan.',
                    'Batalkan pengajuan',
                  ) &&
                  c.mounted) {
                await perform(
                  c,
                  () => vm.cancel(id),
                  done: 'Pengajuan dibatalkan.',
                );
              }
            },
            child: const Text('Batalkan pengajuan'),
          ),
      ]),
    );
  }
}

class ReturnForm extends StatefulWidget {
  final String id;
  const ReturnForm(this.id, {super.key});
  @override
  State<ReturnForm> createState() => _ReturnFormState();
}

class _ReturnFormState extends State<ReturnForm> {
  String condition = 'baik', note = '';
  String? photo;
  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    return Scaffold(
      appBar: AppBar(title: const Text('Catat pengembalian')),
      body: SheetBody([
        Photo(
          local: photo,
          condition: true,
          height: 160,
          width: double.infinity,
        ),
        TextButton.icon(
          onPressed: () => perform(c, () async {
            final f = await vm.media!.pick(ImageSource.camera);
            if (f != null && mounted) setState(() => photo = f);
          }),
          icon: const Icon(Icons.photo_camera),
          label: const Text('Ambil foto kondisi'),
        ),
        selectField(
          'Kondisi akhir',
          condition,
          kondisiBarang,
          (v) => setState(() => condition = v),
        ),
        field('Catatan', (v) => note = v, lines: 3, required: false),
        SubmitButton('Simpan pengembalian', () async {
          await vm.process(
            'kembalikan',
            widget.id,
            condition: condition,
            note: note,
            photo: photo,
          );
          if (c.mounted) {
            toast(c, 'Pengembalian tercatat.', success: true);
            Navigator.pop(c);
          }
        }),
      ]),
    );
  }
}
