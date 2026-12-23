import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'ink.dart';

/// Assinatura ou rubrica guardada para usar de novo.
class SavedInk {
  const SavedInk({required this.id, required this.initials, required this.color, required this.ink});
  final int id;
  final bool initials; // rubrica
  final int color; // 0xRRGGBB
  final Ink ink;
}

/// Assinaturas guardadas no cofre do sistema (Keystore no Android, DPAPI no Windows), nunca no settings.json: não vão
/// no backup das configurações nem ficam num arquivo que outro app leia.
class SavedInks extends ChangeNotifier {
  SavedInks._();
  static final instance = SavedInks._();

  static const _storage = FlutterSecureStorage();
  static const _key = 'pdf-signatures';

  List<SavedInk> _items = const [];
  List<SavedInk> get items => _items;
  Future<void>? _loading;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final text = await _storage.read(key: _key);
      if (text == null) return;
      _items = [
        for (final j in (jsonDecode(text) as List).cast<Map<String, Object?>>())
          SavedInk(
            id: j['id']! as int,
            initials: j['r'] == true,
            color: j['c']! as int,
            ink: Ink.fromJson(j['t']! as Map<String, Object?>),
          ),
      ];
      notifyListeners();
    } on Object catch (e) {
      debugPrint('Assinaturas guardadas não abriram: $e'); // cofre indisponível: a pessoa assina de novo
    }
  }

  Future<void> _save(List<SavedInk> next) async {
    if (next.isEmpty) {
      await _storage.delete(key: _key);
    } else {
      await _storage.write(
        key: _key,
        value: jsonEncode([
          for (final s in next) {'id': s.id, 'r': s.initials, 'c': s.color, 't': s.ink.toJson()},
        ]),
      );
    }
    _items = next;
    notifyListeners();
  }

  Future<void> add(Ink ink, {required bool initials, required int color}) async {
    await load();
    final id = DateTime.now().microsecondsSinceEpoch;
    await _save([SavedInk(id: id, initials: initials, color: color, ink: ink), ..._items]);
  }

  Future<void> remove(SavedInk s) async {
    await load();
    await _save([
      for (final o in _items)
        if (o.id != s.id) o,
    ]);
  }

  @visibleForTesting
  void reset() {
    _items = const [];
    _loading = null;
  }
}
