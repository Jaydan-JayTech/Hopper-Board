import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../board/settings.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Asks for the staff PIN. True if it was right (or no PIN is set yet).
Future<bool> askStaffPin(BuildContext context, BoardSettings settings, {String why = 'Staff only'}) async {
  if (!settings.hasPin) return true;
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) => Theme(data: buildTheme(Brightness.light, pro: settings.pro), child: _PinDialog(settings: settings, why: why)),
  );
  return ok == true;
}

/// Sets a new staff PIN (asked twice). True if it was saved.
Future<bool> setStaffPin(BuildContext context, BoardSettings settings) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => Theme(data: buildTheme(Brightness.light, pro: settings.pro), child: _NewPinDialog(settings: settings)),
  );
  return ok == true;
}

class _PinField extends StatelessWidget {
  const _PinField({required this.controller, required this.onSubmitted, this.autofocus = false});
  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: c.side(2));
    return TextField(
      controller: controller,
      autofocus: autofocus,
      obscureText: true,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(12)],
      onSubmitted: onSubmitted,
      textAlign: TextAlign.center,
      style: display(30, c.ink),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: c.pro ? c.lineSoft : c.panel,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: BorderSide(color: c.accent, width: c.pro ? 1.5 : 2)),
      ),
    );
  }
}

class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.settings, required this.why});
  final BoardSettings settings;
  final String why;
  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _ctl = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _showLock();
  }

  void _showLock() {
    final left = widget.settings.lockedFor(DateTime.now());
    if (left != null) _error = 'Too many wrong tries. Try again in ${left.inMinutes + 1} min.';
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_busy || _ctl.text.isEmpty) return;
    setState(() => _busy = true);
    final r = await widget.settings.checkPin(_ctl.text);
    if (!mounted) return;
    switch (r) {
      case PinResult.ok:
        Navigator.of(context).pop(true);
        return;
      case PinResult.wrong:
        _error = 'That’s not the staff PIN. ${widget.settings.triesLeft} tries left.';
      case PinResult.locked:
        _error = null;
        _showLock();
    }
    _ctl.clear();
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            MonoLabel(widget.why),
            const SizedBox(height: 6),
            Text('Staff PIN', style: display(30, c.ink)),
            const SizedBox(height: 16),
            _PinField(controller: _ctl, autofocus: true, onSubmitted: (_) => _go()),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: body(14, c.danger, weight: FontWeight.w600)),
            ],
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: ChunkyButton(label: 'Cancel', onPressed: () => Navigator.of(context).pop(false), expand: true)),
              const SizedBox(width: 12),
              Expanded(
                child: ChunkyButton(
                  label: _busy ? 'Checking…' : 'Unlock',
                  kind: ButtonStyleKind.primary,
                  expand: true,
                  onPressed: _busy ? null : _go,
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _NewPinDialog extends StatefulWidget {
  const _NewPinDialog({required this.settings});
  final BoardSettings settings;
  @override
  State<_NewPinDialog> createState() => _NewPinDialogState();
}

class _NewPinDialogState extends State<_NewPinDialog> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    if (_a.text.length < 4) {
      setState(() => _error = 'Use at least 4 numbers.');
      return;
    }
    if (_a.text != _b.text) {
      setState(() => _error = 'The two PINs don’t match.');
      return;
    }
    setState(() => _busy = true);
    await widget.settings.setPin(_a.text);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const MonoLabel('Staff only'),
            const SizedBox(height: 6),
            Text(widget.settings.hasPin ? 'Change the staff PIN' : 'Set a staff PIN', style: display(28, c.ink)),
            const SizedBox(height: 6),
            Text('Needed to open setup or close Hopper Board.', style: body(14, c.soft)),
            const SizedBox(height: 16),
            Text('New PIN', style: body(12, c.muted, weight: FontWeight.w600)),
            const SizedBox(height: 4),
            _PinField(controller: _a, autofocus: true, onSubmitted: (_) {}),
            const SizedBox(height: 12),
            Text('Same again', style: body(12, c.muted, weight: FontWeight.w600)),
            const SizedBox(height: 4),
            _PinField(controller: _b, onSubmitted: (_) => _save()),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: body(14, c.danger, weight: FontWeight.w600)),
            ],
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: ChunkyButton(label: 'Cancel', onPressed: () => Navigator.of(context).pop(false), expand: true)),
              const SizedBox(width: 12),
              Expanded(
                child: ChunkyButton(
                  label: _busy ? 'Saving…' : 'Save PIN',
                  kind: ButtonStyleKind.primary,
                  expand: true,
                  onPressed: _busy ? null : _save,
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
