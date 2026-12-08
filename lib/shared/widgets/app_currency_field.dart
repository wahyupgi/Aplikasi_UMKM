import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/utils/currency_formatter.dart';

/// Input nominal Rupiah bulat dengan pemisah ribuan otomatis (`10.000`).
class AppCurrencyField extends StatefulWidget {
  const AppCurrencyField({
    super.key,
    required this.label,
    this.initialAmount = 0,
    this.controller,
    this.hintText = '0',
    this.helperText,
    this.validator,
    this.onAmountChanged,
    this.enabled = true,
  });

  final String label;
  final int initialAmount;
  final TextEditingController? controller;
  final String? hintText;
  final String? helperText;
  final FormFieldValidator<String>? validator;
  final ValueChanged<int>? onAmountChanged;
  final bool enabled;

  @override
  State<AppCurrencyField> createState() => _AppCurrencyFieldState();
}

class _AppCurrencyFieldState extends State<AppCurrencyField> {
  late final TextEditingController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller =
        widget.controller ??
        TextEditingController(
          text: widget.initialAmount > 0
              ? CurrencyFormatter.format(
                  widget.initialAmount,
                  withPrefix: false,
                )
              : '',
        );
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _handleChanged(String raw) {
    final amount = CurrencyFormatter.parse(raw);
    final formatted = amount == 0 && raw.trim().isEmpty
        ? ''
        : CurrencyFormatter.format(amount, withPrefix: false);

    if (_controller.text != formatted) {
      _controller.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    widget.onAmountChanged?.call(amount);
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: _controller,
      enabled: widget.enabled,
      keyboardType: TextInputType.number,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.digitsOnly,
      ],
      validator: widget.validator,
      onChanged: _handleChanged,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hintText,
        helperText: widget.helperText,
        prefixText: 'Rp ',
      ),
    );
  }
}
