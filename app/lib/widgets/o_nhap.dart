import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Ô nhập chữ có viền. Lỗi hiện bằng `loi` ngay dưới ô (không dùng hộp thoại).
class ONhap extends StatelessWidget {
  const ONhap({
    super.key,
    required this.nhan,
    this.controller,
    this.loi,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.inputFormatters,
    this.autofillHints,
    this.maxLength,
    this.hienDemChu = false,
    this.goiY,
    this.soDong = 1,
    this.readOnly = false,
    this.onTap,
    this.prefixIcon,
    this.suffixIcon,
  });

  final String nhan;
  final TextEditingController? controller;
  final String? loi;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final int? maxLength;

  /// Hiện bộ đếm "12/200" dưới ô (khi có `maxLength`).
  final bool hienDemChu;

  /// Dòng gợi ý nhỏ dưới ô (ẩn khi đang báo lỗi).
  final String? goiY;

  /// Số dòng tối đa của ô (ô ghi chú nhiều dòng).
  final int soDong;
  final bool readOnly;
  final VoidCallback? onTap;
  final Widget? prefixIcon;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      textInputAction: textInputAction,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      inputFormatters: inputFormatters,
      autofillHints: autofillHints,
      maxLength: maxLength,
      minLines: 1,
      maxLines: soDong,
      readOnly: readOnly,
      onTap: onTap,
      decoration: InputDecoration(
        labelText: nhan,
        border: const OutlineInputBorder(),
        prefixIcon: prefixIcon,
        suffixIcon: suffixIcon,
        errorText: loi,
        helperText: goiY,
        helperMaxLines: 2,
        errorMaxLines: 3,
        counterText: maxLength == null || hienDemChu ? null : '',
      ),
    );
  }
}
