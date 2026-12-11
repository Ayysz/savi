import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/inventaris.dart';
import '../widgets/common.dart';
import 'peminjaman.dart';

class BarangList extends StatefulWidget {
  const BarangList({super.key});
  @override
  State<BarangList> createState() => _BarangListState();
}

class _BarangListState extends State<BarangList> {
  String search = '', category = '';
  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    final items = vm.barang
        .where(
          (b) =>
              (category.isEmpty || b['kategori'] == category) &&
              b['nama'].toString().toLowerCase().contains(
                search.trim().toLowerCase(),
              ),
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: SearchBar(
            hintText: 'Cari nama barang',
            leading: const Icon(Icons.search),
            elevation: const WidgetStatePropertyAll(0),
            onChanged: (v) => setState(() => search = v),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final k in ['', ...kategoriBarang])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(k.isEmpty ? 'Semua' : label(k)),
                    selected: category == k,
                    onSelected: (_) => setState(() => category = k),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => refresh(c),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              itemCount: items.isEmpty ? 1 : items.length,
              itemBuilder: (_, i) {
                if (items.isEmpty) {
                  return EmptyState(
                    vm.barang.isEmpty
                        ? 'Belum ada barang di inventaris.'
                        : 'Tidak ada barang yang cocok.',
                  );
                }
                final b = items[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(10),
                      leading: Photo(
                        local: b['foto_local_path'],
                        object: b['foto_url'],
                      ),
                      title: Text(
                        b['nama'],
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(label(b['kategori'])),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "${b['stok_tersedia']} / ${b['stok_total']}",
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          b['sync_status'] == 'synced'
                              ? const Text('tersedia')
                              : Icon(
                                  b['sync_status'] == 'failed'
                                      ? Icons.cloud_off
                                      : Icons.cloud_upload_outlined,
                                  size: 16,
                                ),
                        ],
                      ),
                      onTap: () => page(c, BarangDetail(b['uuid'])),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class BarangDetail extends StatelessWidget {
  final String id;
  const BarangDetail(this.id, {super.key});
  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    final b = vm.barang.where((r) => r['uuid'] == id).firstOrNull;
    if (b == null) {
      return const Scaffold(body: Center(child: Text('Barang sudah dihapus.')));
    }
    final history = vm.loans.where((p) => p['barang_id'] == id);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail barang'),
        actions: vm.admin
            ? [
                IconButton(
                  tooltip: 'Ubah barang',
                  onPressed: () => page(c, BarangForm(item: b)),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Hapus barang',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (!await confirm(
                          c,
                          'Hapus barang?',
                          b['nama'],
                          'Hapus',
                        ) ||
                        !c.mounted) {
                      return;
                    }
                    if (await perform(
                          c,
                          () => vm.deleteBarang(id),
                          done: 'Barang dihapus.',
                        ) &&
                        c.mounted) {
                      Navigator.pop(c);
                    }
                  },
                ),
              ]
            : null,
      ),
      body: SheetBody([
        Photo(
          local: b['foto_local_path'],
          object: b['foto_url'],
          width: double.infinity,
          height: 190,
        ),
        Section(label(b['kategori'])),
        Text(b['nama'], style: Theme.of(c).textTheme.headlineMedium),
        Text(b['deskripsi'] ?? ''),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: const Text('Stok tersedia'),
                trailing: Text("${b['stok_tersedia']} / ${b['stok_total']}"),
              ),
              ListTile(
                leading: const Icon(Icons.place_outlined),
                title: Text(b['lokasi_simpan'] ?? '—'),
                subtitle: const Text('Lokasi simpan'),
              ),
              ListTile(
                leading: const Icon(Icons.fact_check_outlined),
                title: Text(label(b['kondisi'])),
                subtitle: const Text('Kondisi'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: b['stok_tersedia'] > 0
              ? () => page(c, PinjamForm(b))
              : null,
          icon: const Icon(Icons.post_add),
          label: const Text('Ajukan pinjam'),
        ),
        const Section('Riwayat peminjaman'),
        if (history.isEmpty)
          const EmptyState('Belum ada peminjaman untuk barang ini.')
        else
          for (final p in history) LoanTile(p),
      ]),
    );
  }
}

class BarangForm extends StatefulWidget {
  final Data? item;
  const BarangForm({super.key, this.item});
  @override
  State<BarangForm> createState() => _BarangFormState();
}

class _BarangFormState extends State<BarangForm> {
  final form = GlobalKey<FormState>();
  late final Data draft;
  @override
  void initState() {
    super.initState();
    draft = {
      'nama': '',
      'kategori': 'elektronik',
      'kondisi': 'baik',
      'stok_total': 1,
      'deskripsi': '',
      'lokasi_simpan': '',
      ...?widget.item,
    };
  }

  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.item == null ? 'Tambah barang' : 'Ubah barang'),
      ),
      body: Form(
        key: form,
        child: SheetBody([
          Photo(
            local: draft['foto_local_path'],
            object: draft['foto_url'],
            height: 150,
            width: double.infinity,
          ),
          TextButton.icon(
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('Pilih foto barang'),
            onPressed: () async {
              final source = await showModalBottomSheet<ImageSource>(
                context: c,
                builder: (s) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final pair in [
                        (
                          ImageSource.camera,
                          'Kamera',
                          Icons.photo_camera_outlined,
                        ),
                        (
                          ImageSource.gallery,
                          'Galeri',
                          Icons.photo_library_outlined,
                        ),
                      ])
                        ListTile(
                          leading: Icon(pair.$3),
                          title: Text(pair.$2),
                          onTap: () => Navigator.pop(s, pair.$1),
                        ),
                    ],
                  ),
                ),
              );
              if (source == null || !c.mounted) return;
              await perform(c, () async {
                final file = await vm.media!.pick(source);
                if (file != null && mounted) {
                  setState(() => draft['foto_local_path'] = file);
                }
              });
            },
          ),
          field(
            'Nama barang',
            (v) => draft['nama'] = v.trim(),
            initial: draft['nama'],
          ),
          selectField(
            'Kategori',
            draft['kategori'],
            kategoriBarang,
            (v) => setState(() => draft['kategori'] = v),
          ),
          field(
            'Stok total',
            (v) => draft['stok_total'] = int.tryParse(v),
            initial: draft['stok_total'].toString(),
            keyboard: TextInputType.number,
          ),
          selectField(
            'Kondisi',
            draft['kondisi'],
            kondisiBarang,
            (v) => setState(() => draft['kondisi'] = v),
          ),
          field(
            'Lokasi simpan',
            (v) => draft['lokasi_simpan'] = v.trim(),
            initial: draft['lokasi_simpan'],
          ),
          field(
            'Deskripsi',
            (v) => draft['deskripsi'] = v.trim(),
            initial: draft['deskripsi'],
            required: false,
            lines: 3,
          ),
          SubmitButton('Simpan barang', () async {
            if (!form.currentState!.validate()) return;
            final error = cekBarang(draft['nama'], draft['stok_total']);
            if (error != null) throw SaviException(error);
            await vm.saveBarang(widget.item?['uuid'], {
              for (final k in [
                'nama',
                'kategori',
                'kondisi',
                'stok_total',
                'deskripsi',
                'lokasi_simpan',
                'foto_local_path',
              ])
                if (draft[k] != null) k: draft[k],
            });
            if (c.mounted) {
              toast(c, 'Barang disimpan di perangkat.', success: true);
              Navigator.pop(c);
            }
          }),
        ]),
      ),
    );
  }
}
