// T-311 — vehicle document creation screen.
//
// Minimal production flow: document type, number (stored exactly as
// entered), issue/expiry dates, optional claim number (required for
// insurance), issuer, and photo references (text only — capture UI is
// out of scope). Saves through the local-first DocumentRepository:
// readable immediately, queued for sync, no network required. Mirrors
// ServiceEntryScreen deliberately: validate → repo.create → snackbar →
// pop, friendly errors only.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/document_repository.dart';
import '../../domain/models/vehicle_document.dart';
import '../providers/maintenance_providers.dart';

class DocumentEntryScreen extends ConsumerStatefulWidget {
  const DocumentEntryScreen({
    super.key,
    required this.uid,
    required this.bikeId,
  });

  final String uid;
  final String bikeId;

  @override
  ConsumerState<DocumentEntryScreen> createState() =>
      _DocumentEntryScreenState();
}

class _DocumentEntryScreenState extends ConsumerState<DocumentEntryScreen> {
  final _number = TextEditingController();
  final _claimNumber = TextEditingController();
  final _issuer = TextEditingController();
  DocumentType _type = DocumentType.insurance;
  DateTime _issueDate = DateTime.now();
  DateTime _expiryDate = DateTime.now().add(const Duration(days: 365));
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _number.dispose();
    _claimNumber.dispose();
    _issuer.dispose();
    super.dispose();
  }

  String _dateLabel(DateTime date) =>
      '${date.year}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate(bool issue) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: issue ? _issueDate : _expiryDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        if (issue) {
          _issueDate = picked;
        } else {
          _expiryDate = picked;
        }
      });
    }
  }

  Future<void> _save() async {
    // NOTE: the number is intentionally never trimmed or normalized —
    // spaces, hyphens, and case ride exactly as entered (T-311). Only
    // emptiness (after trimming for the check alone) is rejected.
    if (_number.text.trim().isEmpty) {
      setState(() => _error = 'Enter the document number exactly as printed.');
      return;
    }
    if (!_expiryDate.isAfter(_issueDate)) {
      setState(
        () => _error = 'The expiry date must be after the issue date.',
      );
      return;
    }
    if (_type == DocumentType.insurance &&
        _claimNumber.text.trim().isEmpty) {
      setState(
        () => _error = 'Enter the insurance claim number exactly as printed.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(documentRepositoryProvider)
          .create(
            document: VehicleDocument(
              id: const Uuid().v4(),
              type: _type,
              number: _number.text,
              issueDate: _issueDate,
              expiryDate: _expiryDate,
              claimNumber: _claimNumber.text.trim().isEmpty
                  ? null
                  : _claimNumber.text,
              issuer: _issuer.text.trim().isEmpty ? null : _issuer.text.trim(),
            ),
            bikeId: widget.bikeId,
            ownerUid: widget.uid,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Document saved — it will sync when back online.'),
        ),
      );
      if (!mounted) return;
      Navigator.maybePop(context);
    } on InvalidDocumentException catch (e) {
      // Real validation failure: the message already names the problem.
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (_) {
      // Never expose raw exception text to the rider.
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not save the document. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add document')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<DocumentType>(
              initialValue: _type,
              decoration: const InputDecoration(
                labelText: 'Document type',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final type in DocumentType.values)
                  DropdownMenuItem(value: type, child: Text(type.label)),
              ],
              onChanged: _busy
                  ? null
                  : (v) {
                      if (v != null) setState(() => _type = v);
                    },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _number,
              decoration: const InputDecoration(
                labelText: 'Document number (exactly as printed)',
                hintText: 'e.g. AB 12-CD 3456',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.characters,
              enabled: !_busy,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: Text('Issued: ${_dateLabel(_issueDate)}')),
                TextButton(
                  onPressed: _busy ? null : () => _pickDate(true),
                  child: const Text('Change'),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(child: Text('Expires: ${_dateLabel(_expiryDate)}')),
                TextButton(
                  onPressed: _busy ? null : () => _pickDate(false),
                  child: const Text('Change'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _claimNumber,
              decoration: const InputDecoration(
                labelText: 'Claim number (insurance only)',
                border: OutlineInputBorder(),
              ),
              enabled: !_busy,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _issuer,
              decoration: const InputDecoration(
                labelText: 'Insurer / authority (optional)',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.words,
              enabled: !_busy,
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
              ),
            ElevatedButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save document'),
            ),
          ],
        ),
      ),
    );
  }
}
