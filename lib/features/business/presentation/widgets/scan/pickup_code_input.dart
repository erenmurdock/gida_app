import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';

/// 6 haneli teslim kodu girişi: 6 ayrı rakam kutusu.
///
/// Altta tek, görünmez bir metin alanı vardır; kutular onun içeriğini
/// gösterir. Böylece sayısal klavye, otomatik ileri geçiş (sıradaki kutu
/// vurgulanır), silince bir önceki kutuya dönme ve yapıştırma ("418 207"
/// gibi boşluklu da olsa) platformdan bağımsız çalışır.
class PickupCodeInput extends StatefulWidget {
  const PickupCodeInput({
    super.key,
    required this.controller,
    this.focusNode,
    this.onSubmitted,
    this.enabled = true,
  });

  static const length = 6;

  /// Testler ve erişilebilirlik için metin alanının anahtarı.
  static const fieldKey = ValueKey('pickup-code-field');

  final TextEditingController controller;
  final FocusNode? focusNode;

  /// 6 hane dolu ve klavyede "Bitti"ye basıldı.
  final ValueChanged<String>? onSubmitted;
  final bool enabled;

  @override
  State<PickupCodeInput> createState() => _PickupCodeInputState();
}

class _PickupCodeInputState extends State<PickupCodeInput> {
  FocusNode? _ownFocusNode;

  FocusNode get _focusNode =>
      widget.focusNode ?? (_ownFocusNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    _focusNode.addListener(_changed);
  }

  @override
  void didUpdateWidget(PickupCodeInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focusNode.removeListener(_changed);
    _ownFocusNode?.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final code = widget.controller.text;
    final focused = _focusNode.hasFocus;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      label: 'Teslim kodu, ${code.length} / ${PickupCodeInput.length} hane',
      child: Stack(
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                for (var i = 0; i < PickupCodeInput.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _DigitBox(
                      digit: i < code.length ? code[i] : '',
                      active:
                          focused &&
                          (i == code.length ||
                              (code.length == PickupCodeInput.length &&
                                  i == PickupCodeInput.length - 1)),
                      style: textTheme.headlineSmall,
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Kutuların üstünde, görünmez: dokununca klavye açılır.
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: TextField(
                key: PickupCodeInput.fieldKey,
                controller: widget.controller,
                focusNode: _focusNode,
                enabled: widget.enabled,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.oneTimeCode],
                showCursor: false,
                maxLength: PickupCodeInput.length,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(PickupCodeInput.length),
                ],
                onSubmitted: (value) {
                  if (value.length == PickupCodeInput.length) {
                    widget.onSubmitted?.call(value);
                  }
                },
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  counterText: '',
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DigitBox extends StatelessWidget {
  const _DigitBox({
    required this.digit,
    required this.active,
    required this.style,
  });

  final String digit;
  final bool active;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active ? AppColors.primary : AppColors.neutralLight,
          width: active ? 2 : 1.5,
        ),
      ),
      child: Text(
        digit,
        style: style?.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
