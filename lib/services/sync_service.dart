import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../helpers/db_helper.dart';
import 'remote_backend.dart';

bool networkFailure(Object e) =>
    e is SocketException ||
    e is TimeoutException ||
    e is http.ClientException ||
    e is AuthRetryableFetchException ||
    (e is StorageException &&
        int.tryParse(e.statusCode ?? '') != null &&
        int.parse(e.statusCode!) >= 500) ||
    (e is PostgrestException && const ['502', '503', '504'].contains(e.code));

class SyncService {
  final DbHelper local;
  final SaviRemoteBackend remote;
  Future<void>? _active;
  final String? userId;
  SyncService(this.local, this.remote, {this.userId});
  Future<void> run({bool retry = false}) {
    return _active ??= _sync(retry).whenComplete(() => _active = null);
  }

  Future<void> _sync(bool retry) async {
    if (retry) {
      await local.db.update('sync_queue', {
        'attempt_count': 0,
        'failed': 0,
        'last_error': null,
      });
    }
    final blocked = <String>{};
    for (final task in await local.queue()) {
      final table = task['entity'] as String;
      final uuid = task['entity_uuid'] as String;
      final key = '$table/$uuid';
      if (task['failed'] == 1 || blocked.contains(key)) {
        blocked.add(key);
        continue;
      }
      final id = task['id'];
      final job = await local.db.transaction((tx) async {
        final current = (await tx.query(
          'sync_queue',
          where: 'id=?',
          whereArgs: [id],
        )).firstOrNull;
        if (current != null) {
          await tx.rawUpdate(
            'UPDATE sync_queue SET attempt_count=attempt_count+1 WHERE id=?',
            [id],
          );
        }
        return current;
      });
      if (job == null) continue;
      try {
        final row = await remote.push(
          table,
          uuid,
          job['operation'] as String,
          jsonDecode(job['payload'] as String),
        );
        await local.db.transaction((tx) async {
          await tx.delete('sync_queue', where: 'id=?', whereArgs: [id]);
          await local.applyServer(tx, table, row);
        });
      } catch (e) {
        final network = networkFailure(e);
        final failed = !network || (job['attempt_count'] as int) >= 4;
        await local.db.transaction((tx) async {
          await tx.update(
            'sync_queue',
            {
              'failed': failed ? 1 : 0,
              'last_error': network
                  ? 'Koneksi ke server terputus.'
                  : e.toString(),
            },
            where: 'id=?',
            whereArgs: [id],
          );
          if (failed) {
            await tx.update(
              'sync_queue',
              {
                'failed': 1,
                'last_error': 'Perubahan sebelumnya pada data ini gagal.',
              },
              where: 'entity=? AND entity_uuid=? AND id>?',
              whereArgs: [table, uuid, id],
            );
            await tx.update(
              table,
              {'sync_status': 'failed'},
              where: 'uuid=?',
              whereArgs: [uuid],
            );
          }
        });
        if (network) rethrow;
        blocked.add(key);
        final authoritative = await remote.find(table, uuid);
        if (authoritative != null) {
          await local.db.transaction(
            (tx) => local.applyServer(tx, table, authoritative),
          );
        }
      }
    }
    for (final entity in entities) {
      final since = await local.cursor(entity);
      String? newest = since;
      for (var page = 0; ; page += 200) {
        final rows = await remote.pull(entity, since, page);
        await local.db.transaction((tx) async {
          for (final row in rows) {
            await local.applyServer(tx, entity, row);
          }
        });
        if (rows.isNotEmpty) newest = rows.last['updated_at'] as String;
        if (rows.length < 200) break;
      }
      if (newest != null) {
        await local.db.insert('sync_meta', {
          'k': entity,
          'v': newest,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (entity == 'profiles' && userId != null) {
        await local.db.transaction((tx) async {
          final profile = (await tx.query(
            'profiles',
            columns: ['role'],
            where: 'uuid=?',
            whereArgs: [userId],
          )).firstOrNull;
          final role = profile?['role'];
          final previous = (await tx.query(
            'sync_meta',
            where: 'k=?',
            whereArgs: ['role'],
          )).firstOrNull?['v'];
          if (role == null || previous == role) return;
          await tx.delete('sync_meta', where: 'k=?', whereArgs: ['peminjaman']);
          if (role != 'admin') {
            await tx.delete(
              'peminjaman',
              where: 'peminjam_id<>?',
              whereArgs: [userId],
            );
          }
          await tx.insert('sync_meta', {
            'k': 'role',
            'v': role,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        });
      }
    }
  }
}
