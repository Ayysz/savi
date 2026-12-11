import 'dart:convert';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../models/inventaris.dart';

const entities = ['profiles', 'barang', 'peminjaman'];

class DbHelper {
  final Database db;
  DbHelper(this.db);
  static Future<DbHelper> open(
    String userId, {
    DatabaseFactory? factory,
    String? location,
  }) async {
    final engine = factory ?? databaseFactory;
    final name =
        location ??
        path.join(await engine.getDatabasesPath(), 'savi_$userId.db');
    return DbHelper(
      await engine.openDatabase(
        name,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            const meta =
                'id INTEGER PRIMARY KEY AUTOINCREMENT, uuid TEXT NOT NULL UNIQUE, created_at TEXT, updated_at TEXT, deleted_at TEXT, sync_status TEXT NOT NULL DEFAULT \'synced\', confirmed TEXT';
            await db.execute(
              'CREATE TABLE profiles ($meta, nama TEXT, nim TEXT, role TEXT)',
            );
            await db.execute(
              'CREATE TABLE barang ($meta, nama TEXT, kategori TEXT, deskripsi TEXT, stok_total INTEGER, stok_tersedia INTEGER DEFAULT 0, kondisi TEXT, lokasi_simpan TEXT, foto_url TEXT, foto_local_path TEXT, created_by TEXT)',
            );
            await db.execute(
              'CREATE TABLE peminjaman ($meta, barang_id TEXT, peminjam_id TEXT, jumlah INTEGER, tanggal_pinjam TEXT, tanggal_jatuh_tempo TEXT, status TEXT DEFAULT \'menunggu\', keperluan TEXT, latitude REAL, longitude REAL, alamat_pemakaian TEXT, tanggal_kembali TEXT, kondisi_kembali TEXT, catatan_kembali TEXT, foto_kondisi_url TEXT, alasan_tolak TEXT, diproses_oleh TEXT)',
            );
            await db.execute(
              'CREATE TABLE sync_queue(id INTEGER PRIMARY KEY AUTOINCREMENT, entity TEXT NOT NULL, entity_uuid TEXT NOT NULL, operation TEXT NOT NULL, payload TEXT NOT NULL, attempt_count INTEGER DEFAULT 0, failed INTEGER DEFAULT 0, last_error TEXT, created_at TEXT NOT NULL)',
            );
            await db.execute(
              'CREATE INDEX by_entity ON sync_queue(entity,entity_uuid)',
            );
            await db.execute(
              'CREATE INDEX by_barang ON peminjaman(barang_id,status)',
            );
            await db.execute(
              'CREATE TABLE sync_meta(k TEXT PRIMARY KEY,v TEXT NOT NULL)',
            );
          },
        ),
      ),
    );
  }

  Future<List<Data>> rows(String entity) => db.query(
    entity,
    where: 'deleted_at IS NULL',
    orderBy: entity == 'peminjaman' ? 'created_at DESC' : 'nama COLLATE NOCASE',
  );
  Future<List<Data>> queue() => db.query('sync_queue', orderBy: 'id');
  static Data remoteToLocal(Data data) => {
    for (final e in data.entries)
      if (e.key != 'id') e.key: e.value,
    'uuid': data['id'],
    'confirmed': jsonEncode(data),
  };
  static Future<void> put(
    DatabaseExecutor tx,
    String table,
    String id,
    Data data,
  ) async {
    if (await tx.update(table, data, where: 'uuid=?', whereArgs: [id]) == 0) {
      await tx.insert(table, {'uuid': id, ...data});
    }
  }

  Future<void> save(String entity, String id, String op, Data changes) =>
      db.transaction((tx) async {
        final rows = await tx.query(entity, where: 'uuid=?', whereArgs: [id]);
        final old = rows.firstOrNull ?? {};
        final delta = {
          for (final e in changes.entries)
            if (old[e.key] != e.value) e.key: e.value,
        };
        if (delta.isEmpty && op == 'update') return;
        final now = DateTime.now().toUtc().toIso8601String();
        final jobs = await tx.query(
          'sync_queue',
          where: 'entity=? AND entity_uuid=?',
          whereArgs: [entity, id],
          orderBy: 'id DESC',
          limit: 1,
        );
        if (jobs.isNotEmpty && jobs.first['failed'] == 1) {
          throw const SaviException(
            'Selesaikan perubahan gagal di Status Sinkron dahulu.',
          );
        }
        final previous = jobs.firstOrNull;
        if (previous != null &&
            previous['operation'] == 'update' &&
            op == 'update' &&
            previous['attempt_count'] == 0) {
          final merged = {
            ...jsonDecode(previous['payload'] as String) as Data,
            ...delta,
          };
          await tx.update(
            'sync_queue',
            {'payload': jsonEncode(merged)},
            where: 'id=?',
            whereArgs: [previous['id']],
          );
        } else {
          await tx.insert('sync_queue', {
            'entity': entity,
            'entity_uuid': id,
            'operation': op,
            'payload': jsonEncode(delta),
            'created_at': now,
          });
        }
        await put(tx, entity, id, {
          ...delta,
          'sync_status': 'pending',
          'updated_at': now,
          if (old.isEmpty) 'created_at': now,
        });
      });
  Future<void> applyServer(DatabaseExecutor tx, String entity, Data row) async {
    final id = row['id'] as String;
    final jobs = await tx.query(
      'sync_queue',
      where: 'entity=? AND entity_uuid=?',
      whereArgs: [entity, id],
    );
    if (jobs.any((j) => j['failed'] == 0)) {
      await tx.update(
        entity,
        {'confirmed': jsonEncode(row)},
        where: 'uuid=?',
        whereArgs: [id],
      );
      return;
    }
    final local = remoteToLocal(row);
    if (entity == 'barang') {
      final previous = (await tx.query(
        entity,
        columns: ['foto_url', 'foto_local_path'],
        where: 'uuid=?',
        whereArgs: [id],
      )).firstOrNull;
      final original = previous?['foto_local_path'] as String?;
      final object = row['foto_url'] as String?;
      final matchesUpload =
          original != null &&
          object != null &&
          path.basename(original) == path.posix.basename(object);
      if (previous?['foto_url'] != object && !matchesUpload) {
        local['foto_local_path'] = null;
      }
    }
    await put(tx, entity, id, {
      ...local,
      'sync_status': jobs.isEmpty ? 'synced' : 'failed',
    });
  }

  Future<void> discard(String entity, String uuid) =>
      db.transaction((tx) async {
        final r = (await tx.query(
          entity,
          where: 'uuid=?',
          whereArgs: [uuid],
        )).firstOrNull;
        await tx.delete(
          'sync_queue',
          where: 'entity=? AND entity_uuid=?',
          whereArgs: [entity, uuid],
        );
        if (r?['confirmed'] == null) {
          await tx.delete(entity, where: 'uuid=?', whereArgs: [uuid]);
        } else {
          await tx.update(
            entity,
            {
              ...remoteToLocal(jsonDecode(r!['confirmed'] as String)),
              'sync_status': 'synced',
              if (entity == 'barang') 'foto_local_path': null,
            },
            where: 'uuid=?',
            whereArgs: [uuid],
          );
        }
      });
  Future<String?> cursor(String entity) async =>
      (await db.query(
            'sync_meta',
            where: 'k=?',
            whereArgs: [entity],
          )).firstOrNull?['v']
          as String?;
}
