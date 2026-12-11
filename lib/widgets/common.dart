import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';

import '../models/inventaris.dart';
import '../viewmodels/savi_viewmodel.dart';

class SaviScope extends InheritedNotifier<SaviViewModel> {
  const SaviScope({
    super.key,
    required SaviViewModel model,
    required super.child,
  }) : super(notifier: model);
  static SaviViewModel of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<SaviScope>()!.notifier!;
}

Future<T?> page<T>(BuildContext c, Widget child) =>
    Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => child));
String tanggal(String? iso, {bool time = false}) => iso == null
    ? '—'
    : DateFormat(
        time ? 'd MMM y, HH.mm' : 'd MMM y',
        'id',
      ).format(DateTime.parse(iso).toLocal());
void toast(
  BuildContext c,
  String text, {
  bool bad = false,
  bool success = false,
}) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: bad
            ? const Color(0xffa52626)
            : success
            ? const Color(0xff296448)
            : null,
      ),
    );
}

Future<bool> confirm(
  BuildContext c,
  String title,
  String message,
  String action,
) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
Future<bool> perform(
  BuildContext c,
  Future<void> Function() work, {
  String? done,
}) async {
  try {
    await work();
    if (c.mounted && done != null) toast(c, done, success: true);
    return true;
  } catch (e) {
    if (!c.mounted) return false;
    if (e is PlatformException &&
            (e.code.contains('denied') || e.code.contains('access')) ||
        e is SaviException && e.message.contains('pengaturan')) {
      final open = await confirm(
        c,
        'Izin perangkat diperlukan',
        'Buka pengaturan untuk mengizinkan akses kamera atau lokasi Savi.',
        'Pengaturan',
      );
      if (open) await Geolocator.openAppSettings();
    } else {
      toast(c, SaviViewModel.message(e), bad: true);
    }
    return false;
  }
}

Future<void> refresh(BuildContext c) async {
  final vm = SaviScope.of(c);
  await vm.sync(retry: true);
  if (!c.mounted) return;
  if (!vm.online) {
    toast(c, 'Kamu sedang offline.');
  } else if (vm.error != null) {
    toast(c, vm.error!, bad: true);
  }
}

class SubmitButton extends StatefulWidget {
  final String text;
  final Future<void> Function() action;
  final IconData? icon;
  const SubmitButton(this.text, this.action, {super.key, this.icon});
  @override
  State<SubmitButton> createState() => _SubmitButtonState();
}

class _SubmitButtonState extends State<SubmitButton> {
  bool busy = false;
  @override
  Widget build(BuildContext c) => FilledButton.icon(
    onPressed: busy
        ? null
        : () async {
            setState(() => busy = true);
            try {
              await perform(context, widget.action);
            } finally {
              if (mounted) setState(() => busy = false);
            }
          },
    icon: busy
        ? const SizedBox.square(
            dimension: 17,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(widget.icon ?? Icons.check),
    label: Text(widget.text),
  );
}

class Section extends StatelessWidget {
  final String title;
  const Section(this.title, {super.key});
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(
      title,
      style: Theme.of(c).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

class EmptyState extends StatelessWidget {
  final String text;
  final IconData icon;
  const EmptyState(
    this.text, {
    super.key,
    this.icon = Icons.inventory_2_outlined,
  });
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
    child: Column(
      children: [
        Icon(icon, size: 36, color: Theme.of(c).colorScheme.outline),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center),
      ],
    ),
  );
}

class Status extends StatelessWidget {
  final String value;
  const Status(this.value, {super.key});
  @override
  Widget build(BuildContext c) {
    final (icon, color) = switch (value) {
      'dipinjam' => (Icons.inventory_2_outlined, const Color(0xff28658c)),
      'dikembalikan' => (Icons.check_circle_outline, const Color(0xff317045)),
      'menunggu' => (Icons.schedule, const Color(0xff885600)),
      'ditolak' => (Icons.cancel_outlined, const Color(0xffa52a2a)),
      'terlambat' ||
      'stok_kurang' => (Icons.warning_amber_rounded, const Color(0xffa52a2a)),
      _ => (Icons.block, Colors.blueGrey),
    };
    final dark = Theme.of(c).brightness == Brightness.dark;
    return Chip(
      avatar: Icon(icon, size: 16, color: dark ? Colors.white : color),
      label: Text(label(value)),
      visualDensity: VisualDensity.compact,
      side: BorderSide.none,
      backgroundColor: color.withValues(alpha: dark ? 0.35 : 0.11),
    );
  }
}

class Photo extends StatefulWidget {
  final String? local, object;
  final bool condition;
  final double height, width;
  const Photo({
    super.key,
    this.local,
    this.object,
    this.condition = false,
    this.height = 62,
    this.width = 62,
  });
  @override
  State<Photo> createState() => _PhotoState();
}

class _PhotoState extends State<Photo> {
  Future<File?>? future;
  Object? previous;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    load();
  }

  @override
  void didUpdateWidget(Photo old) {
    super.didUpdateWidget(old);
    load();
  }

  void load() {
    final vm = SaviScope.of(context);
    final key = (widget.local, widget.object, vm.uid, vm.online);
    if (key != previous) {
      previous = key;
      future = vm.media?.photo(
        widget.condition ? 'foto-kondisi' : 'foto-barang',
        widget.object,
        widget.local,
      );
    }
  }

  @override
  Widget build(BuildContext c) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: SizedBox(
      height: widget.height,
      width: widget.width,
      child: FutureBuilder<File?>(
        future: future,
        builder: (_, s) {
          final fallback = ColoredBox(
            color: Theme.of(c).colorScheme.surfaceContainerHighest,
            child: const Center(child: Icon(Icons.inventory_2_outlined)),
          );
          return s.data == null
              ? fallback
              : Image.file(
                  s.data!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, e, st) => fallback,
                );
        },
      ),
    ),
  );
}

class SheetBody extends StatelessWidget {
  final List<Widget> children;
  const SheetBody(this.children, {super.key});
  @override
  Widget build(BuildContext c) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 38),
    children: children,
  );
}

Widget field(
  String title,
  void Function(String) change, {
  String? initial,
  bool required = true,
  TextInputType? keyboard,
  int lines = 1,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: TextFormField(
    initialValue: initial,
    onChanged: change,
    keyboardType: keyboard,
    maxLines: lines,
    decoration: InputDecoration(labelText: title),
    validator: (v) =>
        required && (v ?? '').trim().isEmpty ? 'Isi $title.' : null,
  ),
);
Widget selectField(
  String title,
  String value,
  List<String> items,
  void Function(String) change,
) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: title),
    items: [
      for (final v in items) DropdownMenuItem(value: v, child: Text(label(v))),
    ],
    onChanged: (v) {
      if (v != null) change(v);
    },
  ),
);
