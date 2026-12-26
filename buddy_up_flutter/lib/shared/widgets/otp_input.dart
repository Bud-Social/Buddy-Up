import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';

class OtpInput extends StatefulWidget {
  final int length;
  final void Function(String code) onCompleted;

  /// Fires on every edit with the joined code, so the parent's Verify button
  /// can submit exactly what is on screen.
  final void Function(String code)? onChanged;
  final bool enabled;

  const OtpInput({
    super.key,
    this.length = 6,
    required this.onCompleted,
    this.onChanged,
    this.enabled = true,
  });

  @override
  State<OtpInput> createState() => _OtpInputState();
}

class _OtpInputState extends State<OtpInput> {
  late List<TextEditingController> _controllers;
  late List<FocusNode> _focusNodes;
  String? _lastCompleted;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(widget.length, (_) => TextEditingController());
    _focusNodes = List.generate(widget.length, (_) => FocusNode());
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _onChanged(int index, String value) {
    // A pasted code (or an autofill) arrives as several characters in one box:
    // spread it across the boxes instead of letting maxLength discard it.
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      var cursor = index;
      for (final digit in digits.split('')) {
        if (cursor >= widget.length) break;
        _controllers[cursor].text = digit;
        cursor += 1;
      }
      _focusNodes[cursor.clamp(0, widget.length - 1)].requestFocus();
      _emit();
      return;
    }
    if (value.isNotEmpty && index < widget.length - 1) {
      _focusNodes[index + 1].requestFocus();
    }
    if (index == widget.length - 1 && value.isNotEmpty) {
      _focusNodes[index].unfocus();
    }
    _emit();
  }

  void _emit() {
    final code = _controllers.map((c) => c.text).join();
    widget.onChanged?.call(code);
    if (code.length == widget.length) {
      // One completion per code: editing a middle box after a failed attempt
      // must re-arm it, but a rebuild must not resubmit the same code.
      if (_lastCompleted != code) {
        _lastCompleted = code;
        widget.onCompleted(code);
      }
    } else {
      _lastCompleted = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(widget.length, (index) {
        return SizedBox(
          width: 44,
          height: 52,
          child: TextField(
            controller: _controllers[index],
            focusNode: _focusNodes[index],
            enabled: widget.enabled,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            // No maxLength: it truncates a pasted/autofilled code to one digit
            // before onChanged can spread it across the boxes.
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: cs.surfaceContainerHighest,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: buddyGreenText(context),
                  width: 1.5,
                ),
              ),
            ),
            onChanged: (value) => _onChanged(index, value),
            onEditingComplete: () {},
          ),
        );
      }),
    );
  }
}
