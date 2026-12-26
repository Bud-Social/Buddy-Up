import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/marketplace.dart';
import '../providers/marketplace_provider.dart';

/// Bulk inventory import for one shop: pick a sheet, preview it, then apply.
///
/// The preview is computed and stored by the server, so applying cannot drift
/// from what is on screen. Nothing is written to stock until "Apply" is pressed
/// and the server confirms the batch.
class InventoryImportScreen extends ConsumerStatefulWidget {
  final String handle;

  const InventoryImportScreen({super.key, required this.handle});

  @override
  ConsumerState<InventoryImportScreen> createState() =>
      _InventoryImportScreenState();
}

class _InventoryImportScreenState extends ConsumerState<InventoryImportScreen> {
  PlatformFile? _file;
  Uint8List? _bytes;
  String _mode = 'absolute';
  InventoryImportBatch? _batch;
  List<InventoryImportBatch> _history = const [];
  bool _busy = false;
  bool _loadingHistory = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() => _loadingHistory = true);
    try {
      final raw = await ref
          .read(marketplaceRepositoryProvider)
          .getInventoryImports(widget.handle);
      final data = raw is Map ? raw['data'] : raw;
      if (!mounted) return;
      setState(() {
        _history = data is List
            ? data
                .whereType<Map<String, dynamic>>()
                .map(InventoryImportBatch.fromJson)
                .toList()
            : const [];
      });
    } catch (_) {
      // History is a convenience; the import flow below still works.
      if (mounted) setState(() => _history = const []);
    } finally {
      if (mounted) setState(() => _loadingHistory = false);
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'xlsx', 'pdf'],
    );
    if (result.isEmpty) return;
    final file = result.first;
    final bytes = await file.xFile.readAsBytes();
    if (!mounted) return;
    setState(() {
      _file = file;
      _bytes = bytes;
      _batch = null;
      _error = null;
    });
  }

  Future<void> _preview() async {
    final bytes = _bytes;
    final file = _file;
    if (bytes == null || file == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final raw = await ref.read(marketplaceRepositoryProvider).previewInventoryImport(
            widget.handle,
            MultipartFile.fromBytes(bytes, filename: file.name),
            _mode,
          );
      final data = raw is Map ? raw['data'] : raw;
      if (!mounted) return;
      setState(() {
        _batch = data is Map<String, dynamic>
            ? InventoryImportBatch.fromJson(data)
            : null;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error =
            apiErrorMessage(e, fallback: 'Could not preview that file.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _apply({bool allowPartial = false}) async {
    final batch = _batch;
    if (batch == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final raw = await ref.read(marketplaceRepositoryProvider).confirmInventoryImport(
            widget.handle,
            batch.id,
            {'allow_partial': allowPartial},
          );
      final data = raw is Map ? raw['data'] : raw;
      if (!mounted) return;
      setState(() {
        _batch = data is Map<String, dynamic>
            ? InventoryImportBatch.fromJson(data)
            : null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Inventory import applied.')),
      );
      _loadHistory();
    } catch (e) {
      if (mounted) {
        setState(() => _error =
            apiErrorMessage(e, fallback: 'Could not apply that import.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final batch = _batch;
    if (batch == null) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(marketplaceRepositoryProvider)
          .cancelInventoryImport(widget.handle, batch.id);
      if (!mounted) return;
      setState(() => _batch = null);
      _loadHistory();
    } catch (e) {
      if (mounted) {
        setState(() => _error =
            apiErrorMessage(e, fallback: 'Could not cancel that import.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmWithErrors(InventoryImportBatch batch) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Some rows have errors'),
        content: Text(
          '${batch.errorCount} row(s) cannot be applied. Apply only the valid '
          'rows, or cancel and fix the file first?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'cancel'),
            child: const Text('Fix the file'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'partial'),
            child: const Text('Apply valid rows'),
          ),
        ],
      ),
    );
    if (choice == 'partial') await _apply(allowPartial: true);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final batch = _batch;
    return Scaffold(
      appBar: AppBar(title: const Text('Import stock')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Upload a stock sheet and review it before anything changes. '
            'Accepted: CSV, XLSX, and PDF where enabled. Match by barcode, '
            'then by exact product name.',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.4),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : _pickFile,
                icon: const Icon(Icons.upload_file, size: 16),
                label: const Text('Choose file'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _file?.name ?? 'No file selected',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _mode,
            decoration: const InputDecoration(
              labelText: 'Default mode',
              helperText: 'Rows may override this with a mode column.',
            ),
            items: const [
              DropdownMenuItem(value: 'absolute', child: Text('Set stock to the number')),
              DropdownMenuItem(value: 'delta', child: Text('Adjust stock by the number')),
            ],
            onChanged: (value) => setState(() => _mode = value ?? 'absolute'),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy || _file == null ? null : _preview,
            icon: const Icon(Icons.preview, size: 16),
            label: Text(_busy ? 'Working…' : 'Preview'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(fontSize: 12, color: cs.error, height: 1.4)),
          ],
          if (batch != null) ...[
            const SizedBox(height: 18),
            _BatchCard(batch: batch),
            const SizedBox(height: 10),
            if (batch.status == 'preview')
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy
                          ? null
                          : () => batch.errorCount > 0
                              ? _confirmWithErrors(batch)
                              : _apply(),
                      child: const Text('Apply import'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: _busy ? null : _cancel,
                    child: const Text('Cancel'),
                  ),
                ],
              ),
          ],
          const SizedBox(height: 24),
          Text(
            'Past imports',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          if (_loadingHistory)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_history.isEmpty)
            Text(
              'No imports yet.',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            )
          else
            for (final row in _history)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  row.status == 'applied'
                      ? Icons.check_circle_outline
                      : row.status == 'cancelled'
                          ? Icons.cancel_outlined
                          : Icons.hourglass_empty,
                  size: 18,
                  color: row.status == 'applied'
                      ? BuddyColors.green
                      : cs.onSurfaceVariant,
                ),
                title: Text(row.sourceFilename,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  '${row.status} · ${row.matchedCount} matched'
                  '${row.errorCount > 0 ? ' · ${row.errorCount} errors' : ''}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
        ],
      ),
    );
  }
}

class _BatchCard extends StatelessWidget {
  const _BatchCard({required this.batch});

  final InventoryImportBatch batch;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const shown = 100;
    final rows = batch.rows;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outline.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  batch.status == 'preview' ? 'Preview' : 'Import ${batch.status}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
              ),
              Text(
                '${batch.matchedCount} matched'
                '${batch.errorCount > 0 ? ' · ${batch.errorCount} errors' : ''}',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final row in rows.take(shown))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 26,
                    child: Text(
                      '${row.lineNumber}',
                      style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      row.matchedProductName ??
                          (row.name.isNotEmpty ? row.name : row.barcode),
                      style: TextStyle(fontSize: 12, color: cs.onSurface),
                    ),
                  ),
                  if (row.isValid)
                    Text(
                      '${row.previousQuantity ?? '—'} → ${row.resultingQuantity}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: buddyGreenText(context),
                      ),
                    )
                  else
                    Flexible(
                      child: Text(
                        row.error,
                        style: TextStyle(fontSize: 11, color: cs.error),
                      ),
                    ),
                ],
              ),
            ),
          if (rows.length > shown)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'and ${rows.length - shown} more rows…',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}
