import 'package:flutter/material.dart';

class BuddyInput extends StatefulWidget {
  final String? label;
  final String? hint;
  final String? error;
  final bool obscureText;
  final IconData? prefixIcon;
  final IconData? suffixIcon;
  final VoidCallback? onSuffixTap;
  final TextEditingController? controller;
  final TextInputType keyboardType;
  final bool enabled;
  final int maxLines;

  /// Hard cap on characters, enforced by the field itself. Null = uncapped.
  /// The counter is hidden so the layout matches unbounded inputs.
  final int? maxLength;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;

  const BuddyInput({
    super.key,
    this.label,
    this.hint,
    this.error,
    this.obscureText = false,
    this.prefixIcon,
    this.suffixIcon,
    this.onSuffixTap,
    this.controller,
    this.keyboardType = TextInputType.text,
    this.enabled = true,
    this.maxLines = 1,
    this.maxLength,
    this.validator,
    this.onChanged,
  });

  @override
  State<BuddyInput> createState() => _BuddyInputState();
}

class _BuddyInputState extends State<BuddyInput> {
  bool _obscured = false;

  @override
  void initState() {
    super.initState();
    _obscured = widget.obscureText;
  }

  @override
  Widget build(BuildContext context) {
    // Theme tokens, not the dark-only BuddyColors constants: in the light
    // theme BuddyColors.textPrimary is white on the light fill, which made
    // typed values invisible.
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null) ...[
          Text(
            widget.label!,
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
        ],
        TextFormField(
          controller: widget.controller,
          obscureText: _obscured,
          keyboardType: widget.keyboardType,
          enabled: widget.enabled,
          maxLines: widget.maxLines,
          maxLength: widget.maxLength,
          validator: widget.validator,
          onChanged: widget.onChanged,
          style: TextStyle(color: cs.onSurface, fontSize: 15),
          decoration: InputDecoration(
            filled: true,
            fillColor: cs.surfaceContainerHighest,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: cs.outlineVariant),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: cs.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: cs.primary, width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: cs.error, width: 1.5),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: cs.error, width: 2),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: cs.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            hintText: widget.hint,
            hintStyle: TextStyle(color: cs.onSurfaceVariant),
            errorText: widget.error,
            counterText: widget.maxLength != null ? '' : null,
            prefixIcon: widget.prefixIcon != null
                ? Icon(widget.prefixIcon, size: 18, color: cs.onSurfaceVariant)
                : null,
            suffixIcon: widget.obscureText
                ? IconButton(
                    icon: Icon(
                      _obscured ? Icons.visibility_off : Icons.visibility,
                      size: 18,
                      color: cs.onSurfaceVariant,
                    ),
                    onPressed: () => setState(() => _obscured = !_obscured),
                  )
                : widget.suffixIcon != null
                ? IconButton(
                    icon: Icon(widget.suffixIcon, size: 18),
                    color: cs.onSurfaceVariant,
                    onPressed: widget.onSuffixTap,
                  )
                : null,
          ),
        ),
      ],
    );
  }
}
