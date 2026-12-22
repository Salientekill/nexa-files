import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../l10n/l10n.dart';
import '../../network/transfer_history.dart';
import '../home/hub_tools.dart';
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
    if (!Directory(r.folder).existsSync()) return showSnack(context, context.l10n.netFolderGone);
    Navigator.of(context).popUntil((route) => route.isFirst);
    Nav.instance.openFolder(r.folder);
  }

  @override
  Widget build(BuildContext context) {
    final records = _records;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.netHistoryTitle)),
      body: records == null
          ? const Center(child: CircularProgressIndicator())
          : records.isEmpty
          ? EmptyState(icon: Icons.history_rounded, title: context.l10n.netHistoryEmpty)
          : ListView.builder(
              itemCount: records.length,
              itemBuilder: (context, i) {
                final r = records[i];
                return ListTile(
                  leading: IconBadge(
                    r.sent ? Icons.upload_rounded : Icons.download_rounded,
                    r.sent ? toolColor('send') : receiveColor,
                  ),
                  title: Text(
                    r.sent ? context.l10n.netSentTo(r.peer) : context.l10n.netReceivedFrom(r.peer),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${context.l10n.nItems(r.count)} · ${formatBytes(r.bytes)} · ${formatDate(r.at)}\n'
                    '${AppState.instance.friendlyPath(r.folder)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: true,
                  onTap: () => _openFolder(r),
                  trailing: PopupMenuButton<bool>(
                    tooltip: context.l10n.netMore,
                    onSelected: (open) => open ? _openFolder(r) : _delete(r),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: true, child: Text(context.l10n.openFolder)),
                      PopupMenuItem(value: false, child: Text(context.l10n.netDeleteRecord)),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
