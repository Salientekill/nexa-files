import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/checksum.dart';
import '../../core/jobs.dart';
import 'common.dart';

Job<Map<String, String>> _checksumJob(String path) => Job.start((_) => fileChecksums(path));

/// Bloco "Verificar integridade" nos detalhes do arquivo: calcula hashes e confere com um colado.
class ChecksumSection extends StatefulWidget {
  const ChecksumSection({super.key, required this.path});
  final String path;

  @override
  State<ChecksumSection> createState() => _ChecksumSectionState();
}

class _ChecksumSectionState extends State<ChecksumSection> {
  Job<Map<String, String>>? _job;
  Map<String, String>? _sums;
  String? _error;

  @override
  void dispose() {
    _job?.cancel(); // fechou a folha antes de terminar: para o cálculo
    super.dispose();
  }

  Future<void> _compute() async {
    final job = _checksumJob(widget.path);
    setState(() => _job = job);
    try {
      final sums = await job.result;
      if (mounted) setState(() => _sums = sums);
    } on JobCancelled {
      return;
    } on Object catch (e) {
      if (mounted) setState(() => _error = 'Não foi possível ler o arquivo: $e');
    }
  }

  Future<void> _compare() async {
    final clip = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!mounted) return;
    final pasted = await promptText(context, 'Comparar com hash', initial: clip.trim(), label: 'MD5, SHA-1 ou SHA-256');
    if (pasted == null || !mounted) return;
    final which = matchChecksum(_sums!, pasted);
    showSnack(
      context,
      which != null ? '✓ Confere ($which): arquivo íntegro' : '✗ Não confere: arquivo diferente ou corrompido',
    );
  }

  @override
  Widget build(BuildContext context) {
    final sums = _sums;
    if (_error != null) return Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error));
    if (sums == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: _job == null
            ? OutlinedButton.icon(
                onPressed: _compute,
                icon: const Icon(Icons.verified_rounded),
                label: const Text('Verificar integridade (MD5/SHA)'),
              )
            : const Row(
                children: [
                  SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 12),
                  Text('Calculando hashes…'),
                ],
              ),
      );
    }
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final e in sums.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(width: 80, child: Text(e.key, style: muted)),
                Expanded(
                  child: SelectableText(e.value, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                ),
                IconButton(
                  tooltip: 'Copiar',
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: e.value));
                    showSnack(context, '${e.key} copiado');
                  },
                ),
              ],
            ),
          ),
        TextButton.icon(
          onPressed: _compare,
          icon: const Icon(Icons.compare_arrows_rounded),
          label: const Text('Comparar com um hash'),
        ),
      ],
    );
  }
}
