import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../network/transfer_history.dart';
import '../browser/browser_controller.dart';
import '../shell.dart';
import '../widgets/common.dart';

/// Histórico do Remetente: o que foi enviado e recebido, com "Abrir a pasta" e "Apagar registro".
class TransferHistoryPage extends StatefulWidget {
  const TransferHistoryPage({super.key});

  @override
  State<TransferHistoryPage> createState() => _TransferHistoryPageState();
}

class _TransferHistoryPageState extends State<TransferHistoryPage> {
  List<TransferRecord>? _records;

  @override
  void initState() {
    super.initState();
    TransferHistory.load().then((r) {
      if (mounted) setState(() => _records = r);
    });
  }

  Future<void> _delete(TransferRecord r) async {
    final next = [..._records!]..remove(r);
    setState(() => _records = next);
    await TransferHistory.save(next);
  }

  void _openFolder(TransferRecord r) {
    if (!Directory(r.folder).existsSync()) return showSnack(context, 'A pasta não existe mais');
    Navigator.of(context).popUntil((route) => route.isFirst);
    Nav.instance.value = Nav.files;
    BrowserController.instance.open(r.folder);
  }

  @override
  Widget build(BuildContext context) {
    final records = _records;
    return Scaffold(
      appBar: AppBar(title: const Text('Histórico de envios')),
      body: records == null
          ? const Center(child: CircularProgressIndicator())
          : records.isEmpty
          ? const EmptyState(icon: Icons.history_rounded, title: 'Nada enviado ou recebido ainda')
          : ListView.builder(
              itemCount: records.length,
              itemBuilder: (context, i) {
                final r = records[i];
                return ListTile(
                  leading: Icon(r.sent ? Icons.upload_rounded : Icons.download_rounded),
                  title: Text(
                    '${r.sent ? 'Enviado para' : 'Recebido de'} ${r.peer}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${plural(r.count, 'item', 'itens')} • ${formatBytes(r.bytes)} • ${formatDate(r.at)}\n'
                    '${AppState.instance.friendlyPath(r.folder)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: true,
                  onTap: () => _openFolder(r),
                  trailing: PopupMenuButton<bool>(
                    tooltip: 'Mais',
                    onSelected: (open) => open ? _openFolder(r) : _delete(r),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: true, child: Text('Abrir a pasta')),
                      PopupMenuItem(value: false, child: Text('Apagar registro')),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
