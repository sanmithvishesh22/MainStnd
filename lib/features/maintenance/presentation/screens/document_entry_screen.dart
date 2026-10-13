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

import '../../../../core/theme/app_theme.dart';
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

  // Screen-local MainStnd tokens (same design system as Service entry,
  // Add Bike, and New Fill-up).
  static const _background = AppColors.loginBackground;
  static const _primaryText = Colors.white;
  static const _muted = Color(0xFFB4BDC7);
  static const _accent = AppColors.amber;
  static const _onAccent = AppColors.ink;
  static const _errorText = Color(0xFFFF8A80);
  static const _cardTop = Color(0xFF373E4D);
  static const _cardBottom = Color(0xFF2E3440);
  static const _fieldTop = Color(0xFF404A5E);
  static const _fieldBottom = Color(0xFF354052);
  static const _edge = Color(0xFF6B87AD);

  // Focus state drives the amber field icons. Listeners only repaint;
  // traversal order, keyboards, and validation are unchanged.
  final _numberFocus = FocusNode();
  final _claimFocus = FocusNode();
  final _issuerFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    for (final node in _allFocusNodes) {
      node.addListener(_onFocusChanged);
    }
  }

  List<FocusNode> get _allFocusNodes => [
    _numberFocus,
    _claimFocus,
    _issuerFocus,
  ];

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final node in _allFocusNodes) {
      node.removeListener(_onFocusChanged);
      node.dispose();
    }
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
      setState(() => _error = 'The expiry date must be after the issue date.');
      return;
    }
    if (_type == DocumentType.insurance && _claimNumber.text.trim().isEmpty) {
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
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _primaryText,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Add document',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
      ),
      // Scroll view is a safety net only: the compact rhythm below fits
      // one viewport with the keyboard closed on typical phones, matching
      // the sibling entry screens.
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: _cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _fieldLabel('Document type'),
                    _shell(
                      focused: false,
                      child: DropdownButtonFormField<DocumentType>(
                        initialValue: _type,
                        decoration: _fieldDecoration(
                          hint: '',
                          icon: Icons.description_outlined,
                          focused: false,
                        ),
                        icon: const Icon(Icons.arrow_drop_down, color: _muted),
                        style: const TextStyle(color: _primaryText),
                        items: [
                          for (final type in DocumentType.values)
                            DropdownMenuItem(
                              value: type,
                              child: Text(type.label),
                            ),
                        ],
                        onChanged: _busy
                            ? null
                            : (v) {
                                if (v != null) setState(() => _type = v);
                              },
                      ),
                    ),
                    const SizedBox(height: 8),
                    _fieldLabel('Document number (exactly as printed)'),
                    _shell(
                      focused: _numberFocus.hasFocus,
                      child: TextField(
                        controller: _number,
                        focusNode: _numberFocus,
                        decoration: _fieldDecoration(
                          hint: 'e.g. AB 12-CD 3456',
                          icon: Icons.badge_outlined,
                          focused: _numberFocus.hasFocus,
                        ),
                        style: const TextStyle(color: _primaryText),
                        textCapitalization: TextCapitalization.characters,
                        textInputAction: TextInputAction.next,
                        enabled: !_busy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Issued: ${_dateLabel(_issueDate)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _primaryText),
                          ),
                        ),
                        TextButton(
                          onPressed: _busy ? null : () => _pickDate(true),
                          style: TextButton.styleFrom(foregroundColor: _accent),
                          child: const Text('Change'),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Expires: ${_dateLabel(_expiryDate)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _primaryText),
                          ),
                        ),
                        TextButton(
                          onPressed: _busy ? null : () => _pickDate(false),
                          style: TextButton.styleFrom(foregroundColor: _accent),
                          child: const Text('Change'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _fieldLabel('Claim number (insurance only)'),
                    _shell(
                      focused: _claimFocus.hasFocus,
                      child: TextField(
                        controller: _claimNumber,
                        focusNode: _claimFocus,
                        decoration: _fieldDecoration(
                          hint: 'e.g. CLM-2026-001',
                          icon: Icons.attach_file_outlined,
                          focused: _claimFocus.hasFocus,
                        ),
                        style: const TextStyle(color: _primaryText),
                        textInputAction: TextInputAction.next,
                        onSubmitted: (_) => _issuerFocus.requestFocus(),
                        enabled: !_busy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _fieldLabel('Insurer / authority (optional)'),
                    _shell(
                      focused: _issuerFocus.hasFocus,
                      child: TextField(
                        controller: _issuer,
                        focusNode: _issuerFocus,
                        decoration: _fieldDecoration(
                          hint: 'e.g. KTM Insurance',
                          icon: Icons.business_outlined,
                          focused: _issuerFocus.hasFocus,
                        ),
                        style: const TextStyle(color: _primaryText),
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        enabled: !_busy,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: _errorText),
                    textAlign: TextAlign.center,
                  ),
                ),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _busy ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: _onAccent,
                    disabledBackgroundColor: _accent.withValues(alpha: 0.5),
                    disabledForegroundColor: _onAccent.withValues(alpha: 0.6),
                    elevation: 3,
                    shadowColor: _accent.withValues(alpha: 0.4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: _busy
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _onAccent,
                          ),
                        )
                      : const Text('Save document'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Small label above each field, matching the sibling entry screens.
  static const _labelStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: _primaryText,
  );

  /// Label + tight top gap, shared by every field block.
  Widget _fieldLabel(String text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text, style: _labelStyle),
        const SizedBox(height: 4),
      ],
    );
  }

  /// Deep navy gradient card, same values as the sibling screens.
  static BoxDecoration _cardDecoration() {
    return BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_cardTop, _cardBottom],
      ),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _edge.withValues(alpha: 0.5)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.25),
          blurRadius: 24,
          offset: const Offset(0, 12),
        ),
      ],
    );
  }

  /// Gradient shell behind one input: lighter blue-navy than the parent
  /// card, amber edge when [focused].
  static Widget _shell({required bool focused, required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_fieldTop, _fieldBottom],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: focused ? _accent : _edge.withValues(alpha: 0.55),
          width: focused ? 1.5 : 1.0,
        ),
      ),
      child: child,
    );
  }

  /// Field decoration: hint + leading icon (amber when focused). Dense +
  /// compact icon slot keep the form within one viewport on typical
  /// phones.
  InputDecoration _fieldDecoration({
    required String hint,
    required IconData icon,
    required bool focused,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _muted),
      filled: true,
      fillColor: Colors.transparent,
      isDense: true,
      prefixIcon: Icon(icon, color: focused ? _accent : _muted),
      prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
    );
  }
}
