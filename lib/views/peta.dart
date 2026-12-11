import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/inventaris.dart';
import '../widgets/common.dart';
import '../services/media_service.dart';
import 'peminjaman.dart';

class SaviMap extends StatelessWidget {
  final LatLng center;
  final List<Marker> markers;
  final ValueChanged<LatLng>? onTap;
  final MapController? controller;
  const SaviMap(
    this.center,
    this.markers, {
    super.key,
    this.onTap,
    this.controller,
  });
  @override
  Widget build(BuildContext c) => Stack(
    children: [
      FlutterMap(
        mapController: controller,
        options: MapOptions(
          initialCenter: center,
          initialZoom: 15,
          onPositionChanged: onTap == null
              ? null
              : (camera, gesture) {
                  if (gesture) onTap!(camera.center);
                },
          onTap: onTap == null ? null : (_, point) => onTap!(point),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.unpam.sipeh02.savi',
          ),
          MarkerLayer(markers: markers),
        ],
      ),
      const Positioned(
        bottom: 0,
        right: 0,
        child: ColoredBox(
          color: Colors.white,
          child: Padding(
            padding: EdgeInsets.all(3),
            child: Text(
              '© OpenStreetMap contributors',
              style: TextStyle(color: Colors.black, fontSize: 11),
            ),
          ),
        ),
      ),
    ],
  );
}

String coordinates(LatLng p) =>
    '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}';

class PilihLokasi extends StatefulWidget {
  final LatLng? initial;
  const PilihLokasi(this.initial, {super.key});
  @override
  State<PilihLokasi> createState() => _PilihLokasiState();
}

class _PilihLokasiState extends State<PilihLokasi> {
  late LatLng? selected = widget.initial;
  final map = MapController();
  @override
  void dispose() {
    map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final online = SaviScope.of(c).online;
    return Scaffold(
      appBar: AppBar(title: const Text('Lokasi pemakaian')),
      body: Column(
        children: [
          Expanded(
            child: online
                ? SaviMap(
                    selected ?? const LatLng(-6.346, 106.691),
                    [
                      if (selected != null)
                        Marker(
                          point: selected!,
                          child: const Icon(
                            Icons.location_pin,
                            color: Colors.red,
                            size: 35,
                          ),
                        ),
                    ],
                    controller: map,
                    onTap: (p) => setState(() => selected = p),
                  )
                : const EmptyState(
                    'Peta membutuhkan internet. Gunakan GPS untuk menyimpan koordinat.',
                    icon: Icons.location_off_outlined,
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Text(
                  selected == null
                      ? 'Geser atau ketuk peta, atau gunakan GPS.'
                      : coordinates(selected!),
                ),
                TextButton.icon(
                  onPressed: () async {
                    await perform(c, () async {
                      final p = await LocationService.gps();
                      if (!mounted) return;
                      setState(() => selected = p);
                      if (online) map.move(p, 16);
                    });
                  },
                  icon: const Icon(Icons.my_location),
                  label: const Text('Gunakan lokasi saya'),
                ),
                FilledButton(
                  onPressed: selected == null
                      ? null
                      : () => Navigator.pop(c, selected),
                  child: const Text('Pakai lokasi ini'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PetaLokasi extends StatelessWidget {
  const PetaLokasi({super.key});
  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    final data = vm.loans
        .where((p) => p['status'] == 'dipinjam' && p['latitude'] != null)
        .toList();
    LatLng point(Data p) => LatLng(p['latitude'], p['longitude']);
    return Scaffold(
      appBar: AppBar(title: const Text('Peta lokasi')),
      body: data.isEmpty
          ? const Center(
              child: EmptyState(
                'Belum ada pinjaman aktif dengan lokasi.',
                icon: Icons.map_outlined,
              ),
            )
          : Column(
              children: [
                if (vm.online)
                  Expanded(
                    child: SaviMap(point(data.first), [
                      for (final p in data)
                        Marker(
                          point: point(p),
                          width: 48,
                          height: 48,
                          child: IconButton(
                            tooltip: p['nama_barang'],
                            icon: Icon(
                              Icons.location_pin,
                              size: 36,
                              color: terlambat(p)
                                  ? Colors.red
                                  : const Color(0xff985039),
                            ),
                            onPressed: () => page(c, LoanDetail(p['uuid'])),
                          ),
                        ),
                    ]),
                  ),
                Expanded(
                  child: ListView(
                    children: [
                      for (final p in data)
                        ListTile(
                          leading: const Icon(Icons.place_outlined),
                          title: Text(p['nama_barang']),
                          subtitle: Text(
                            "${p['peminjam_nama']} · ${coordinates(point(p))}",
                          ),
                          onTap: () => page(c, LoanDetail(p['uuid'])),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
