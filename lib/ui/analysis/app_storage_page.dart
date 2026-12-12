import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_storage.dart';
import '../../core/apps.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../widgets/common.dart';

/// Cores das três partes (paleta validada dos gráficos, ver DESIGN.md).
List<Color> _partColors(BuildContext context) {
  final b = Theme.of(context).brightness;
  return [FileKind.apk.color(b), FileKind.document.color(b), FileKind.archive.color(b)];
}

const _partNames = ['App', 'Dados', 'Cache'];

/// Espaço por app (Android 8+): app, dados e cache de cada app, como em Configurações > Apps.
class AppStoragePage extends StatefulWidget {
  const AppStoragePage({super.key});

  @override
  State<AppStoragePage> createState() => _AppStoragePageState();
}

class _AppStoragePageState extends State<AppStoragePage> {
  AppStorageAccess? _access;
  List<AppStorageInfo>? _apps;
  String? _error;
  AppStorageSort _sort = AppStorageSort.total;
  bool _showSystem = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Volta das configurações de Acesso ao uso: confere de novo.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_access != AppStorageAccess.granted) _refresh();
      },
    );
    _refresh();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final access = await appStorageAccess();
      final apps = access == AppStorageAccess.granted ? await appStorageStats() : null;
      if (!mounted) return;
      setState(() {
        _access = access;
        _apps = apps;
        _error = null;
      });
    } on AppStorageDenied {
      if (!mounted) return;
      setState(() {
        _access = AppStorageAccess.denied;
        _apps = null;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _access ??= AppStorageAccess.granted; // mostra o erro com "Tentar de novo"
        _error = e.message ?? '$e';
      });
    }
  }

  Future<void> _grant() async {
    try {
      await openUsageAccessSettings();
    } on PlatformException catch (e) {
      if (mounted) showSnack(context, 'Não foi possível abrir as configurações: ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Espaço por app')),
    body: switch (_access) {
      null => const Center(child: CircularProgressIndicator()),
      AppStorageAccess.notAndroid || AppStorageAccess.unsupported => const EmptyState(
        icon: Icons.apps_rounded,
        title: 'Indisponível neste aparelho',
        message: 'O espaço por app precisa do Android 8 ou mais novo.',
      ),
      AppStorageAccess.denied => _PermissionCard(onGrant: _grant),
      AppStorageAccess.granted when _error != null => EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Não foi possível ler o espaço dos apps',
        message: _error,
        action: FilledButton.tonal(onPressed: _refresh, child: const Text('Tentar de novo')),
      ),
      AppStorageAccess.granted when _apps == null => const Center(child: CircularProgressIndicator()),
      AppStorageAccess.granted => _list(context),
    },
  );

  Widget _list(BuildContext context) {
    final visible = sortAppStorage(_apps!.where((a) => _showSystem || !a.system), _sort);
    final largest = visible.fold<int>(0, (m, a) => a.total > m ? a.total : m);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          _TotalCard(visible),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final (s, label) in const [
                (AppStorageSort.total, 'Total'),
                (AppStorageSort.data, 'Dados'),
                (AppStorageSort.cache, 'Cache'),
                (AppStorageSort.name, 'Nome'),
              ])
                ChoiceChip(label: Text(label), selected: _sort == s, onSelected: (_) => setState(() => _sort = s)),
            ],
          ),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            title: const Text('Mostrar apps do sistema'),
            value: _showSystem,
            onChanged: (v) => setState(() => _showSystem = v),
          ),
          if (visible.isEmpty)
            const EmptyState(icon: Icons.apps_rounded, title: 'Nenhum app para mostrar')
          else
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final a in visible)
                    _AppRow(a, fraction: largest == 0 ? 0 : a.total / largest, onTap: () => _details(a)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _details(AppStorageInfo a) => showModalBottomSheet<void>(
    context: context,
    builder: (ctx) {
      final colors = _partColors(ctx);
      final parts = [a.app, a.data, a.cache];
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: _AppIcon(a.package, size: 48),
                title: Text(a.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(a.package),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: _SplitBar(parts, height: 10),
              ),
              for (var i = 0; i < 3; i++)
                ListTile(
                  dense: true,
                  leading: CircleAvatar(radius: 6, backgroundColor: colors[i]),
                  title: Text(_partNames[i]),
                  trailing: Text(formatBytes(parts[i])),
                ),
              if ((a.externalCache ?? 0) > 0)
                ListTile(
                  dense: true,
                  leading: const SizedBox(width: 12),
                  title: const Text('Cache externo'),
                  trailing: Text(formatBytes(a.externalCache!)),
                ),
              ListTile(
                dense: true,
                leading: const SizedBox(width: 12),
                title: const Text('Total', style: TextStyle(fontWeight: FontWeight.w700)),
                trailing: Text(formatBytes(a.total), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text('Abrir informações do app'),
                onTap: () {
                  Navigator.pop(ctx);
                  openAppDetails(a.package).catchError((Object e) {
                    if (mounted) showSnack(context, 'Não foi possível abrir: $e');
                  });
                },
              ),
              const ListTile(
                leading: Icon(Icons.cleaning_services_outlined),
                title: Text('Limpar cache: abra as informações do app'),
                subtitle: Text('O Android não deixa outros apps limparem o cache de um app.'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({required this.onGrant});
  final VoidCallback onGrant;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBadge(Icons.data_usage_rounded, FileKind.apk.accent, size: 56),
              const SizedBox(height: 16),
              Text(
                'Espaço por app',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'O Android só mostra o espaço de cada app com a permissão Acesso ao uso. '
                'O Nexa usa só os tamanhos; nada sai do aparelho.',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onGrant,
                icon: const Icon(Icons.lock_open_rounded),
                label: const Text('Liberar acesso'),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _TotalCard extends StatelessWidget {
  const _TotalCard(this.apps);
  final List<AppStorageInfo> apps;

  @override
  Widget build(BuildContext context) {
    final parts = [
      apps.fold<int>(0, (s, a) => s + a.app),
      apps.fold<int>(0, (s, a) => s + a.data),
      apps.fold<int>(0, (s, a) => s + a.cache),
    ];
    final colors = _partColors(context);
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${plural(apps.length, 'app', 'apps')} ocupam', style: muted),
            const SizedBox(height: 4),
            Text(
              formatBytes(parts.fold(0, (s, p) => s + p)),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            _SplitBar(parts, height: 12),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                for (var i = 0; i < 3; i++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(radius: 5, backgroundColor: colors[i]),
                      const SizedBox(width: 6),
                      Text('${_partNames[i]} ${formatBytes(parts[i])}', style: muted),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AppRow extends StatelessWidget {
  const _AppRow(this.app, {required this.fraction, required this.onTap});
  final AppStorageInfo app;
  final double fraction; // em relação ao maior app da lista
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: _AppIcon(app.package),
    title: Row(
      children: [
        Expanded(child: Text(app.label, maxLines: 1, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: 8),
        Text(formatBytes(app.total), style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        FractionallySizedBox(
          widthFactor: fraction.clamp(.02, 1),
          alignment: Alignment.centerLeft,
          child: _SplitBar([app.app, app.data, app.cache], height: 4),
        ),
        const SizedBox(height: 6),
        Text(
          'App ${formatBytes(app.app)} • Dados ${formatBytes(app.data)} • Cache ${formatBytes(app.cache)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
    onTap: onTap,
  );
}

/// Barra em três partes (app / dados / cache) proporcionais aos bytes.
class _SplitBar extends StatelessWidget {
  const _SplitBar(this.parts, {required this.height});
  final List<int> parts;
  final double height;

  @override
  Widget build(BuildContext context) {
    final total = parts.fold(0, (s, p) => s + p);
    final colors = _partColors(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < parts.length; i++)
              if (total > 0 && parts[i] > 0)
                Expanded(
                  flex: (parts[i] * 1000 ~/ total).clamp(1, 1000),
                  child: ColoredBox(color: colors[i]),
                ),
          ],
        ),
      ),
    );
  }
}

class _AppIcon extends StatelessWidget {
  const _AppIcon(this.package, {this.size = 40});
  final String package;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: FutureBuilder<Uint8List?>(
      future: appIcon(package),
      builder: (_, snap) => snap.data == null
          ? Icon(Icons.android_rounded, color: Theme.of(context).colorScheme.outline)
          : Image.memory(snap.data!, gaplessPlayback: true),
    ),
  );
}
