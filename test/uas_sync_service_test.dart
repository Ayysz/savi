import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uas_ammar_ayyis/helpers/db_helper.dart';
import 'package:uas_ammar_ayyis/models/inventaris.dart';
import 'package:uas_ammar_ayyis/services/sync_service.dart';
import 'package:uas_ammar_ayyis/services/remote_backend.dart';

class FakeRemoteBackend implements SaviRemoteBackend {
  final data = <String, Data>{};
  final sent = <Data>[];
  Object? failure;
  @override
  Future<Data?> find(String entity, String id) async => data['$entity/$id'];
  @override
  Future<List<Data>> pull(String entity, String? since, int offset) async =>
      offset > 0
      ? []
      : data.entries
            .where((e) => e.key.startsWith('$entity/'))
            .map((e) => e.value)
            .toList();
  @override
  Future<Data> push(String entity, String id, String op, Data payload) async {
    sent.add({'op': op, ...payload});
    if (failure != null) throw failure!;
    return data['$entity/$id'] = {
      ...?data['$entity/$id'],
      ...payload,
      'id': id,
      'updated_at': '2026-12-10T08:00:00Z',
      if (entity == 'barang') 'stok_tersedia': 2,
    };
  }
}

void main() {
  late DbHelper db;
  late FakeRemoteBackend backend;
  late SyncService sync;
  setUp(() async {
    sqfliteFfiInit();
    db = await DbHelper.open(
      'test',
      factory: databaseFactoryFfi,
      location: inMemoryDatabasePath,
    );
    backend = FakeRemoteBackend();
    sync = SyncService(db, backend);
  });
  tearDown(() async => db.db.close());
  test('FIFO, penggabungan update, dan hanya kolom berubah', () async {
    await db.save('barang', 'a', 'insert', {'nama': 'HT', 'stok_total': 2});
    await db.save('barang', 'a', 'update', {'nama': 'Radio', 'stok_total': 2});
    await db.save('barang', 'a', 'update', {'lokasi_simpan': 'Rak A'});
    expect((await db.queue()).length, 2);
    await sync.run();
    expect(backend.sent.map((e) => e['op']), ['insert', 'update']);
    expect(backend.sent.last, {
      'op': 'update',
      'nama': 'Radio',
      'lokasi_simpan': 'Rak A',
    });
    expect(backend.sent.any((e) => e.containsKey('stok_tersedia')), isFalse);
    expect(await db.queue(), isEmpty);
    expect((await db.rows('barang')).single['stok_tersedia'], 2);
  });
  test(
    'Gangguan jaringan dapat dicoba lagi dan pull melindungi perubahan lokal',
    () async {
      await db.save('barang', 'a', 'insert', {'nama': 'HT', 'stok_total': 2});
      backend.failure = const SocketException('offline');
      await expectLater(sync.run(), throwsA(isA<SocketException>()));
      expect((await db.queue()).single['failed'], 0);
      await db.db.transaction(
        (tx) => db.applyServer(tx, 'barang', {'id': 'a', 'nama': 'Lama'}),
      );
      expect((await db.rows('barang')).single['nama'], 'HT');
      backend.failure = null;
      await sync.run();
      expect(await db.queue(), isEmpty);
    },
  );
  test(
    'Pembatalan yang ditolak memulihkan status server dan menyimpan alasan',
    () async {
      backend.data['peminjaman/p'] = {
        'id': 'p',
        'status': 'menunggu',
        'updated_at': '2026-12-10T08:00:00Z',
      };
      await sync.run();
      await db.save('peminjaman', 'p', 'update', {'status': 'dibatalkan'});
      backend.data['peminjaman/p']!['status'] = 'dipinjam';
      backend.failure = const SaviException('Pengajuan sudah diproses');
      await sync.run();
      expect((await db.rows('peminjaman')).single['status'], 'dipinjam');
      final q = (await db.queue()).single;
      expect(q['failed'], 1);
      expect(q['last_error'], contains('diproses'));
      await db.discard('peminjaman', 'p');
      expect((await db.rows('peminjaman')).single['status'], 'dipinjam');
      expect(await db.queue(), isEmpty);
    },
  );
  test('Antrean tetap ada sesudah basis data ditutup', () async {
    final dir = await Directory.systemTemp.createTemp('savi-test-');
    final file = '${dir.path}/savi.db';
    final first = await DbHelper.open(
      'a',
      factory: databaseFactoryFfi,
      location: file,
    );
    await first.save('barang', 'b', 'insert', {'nama': 'Kamera'});
    await first.db.close();
    final second = await DbHelper.open(
      'a',
      factory: databaseFactoryFfi,
      location: file,
    );
    expect(jsonDecode((await second.queue()).single['payload']), {
      'nama': 'Kamera',
    });
    await second.db.close();
    await dir.delete(recursive: true);
  });
}
