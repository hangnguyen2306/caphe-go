import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_loi.dart';
import '../phien.dart';
import '../widgets/nut_chinh.dart';
import '../widgets/o_nhap.dart';

// Cùng dạng với luật của máy chủ; gõ sai thì báo ngay, không tốn một lần xin mã
// (máy chủ không báo email sai ở bước xin mã, để không ai dò được email nào có tài khoản).
final RegExp _dangEmail = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Màn 2. Đăng nhập: bước 1 nhập email để nhận mã, bước 2 nhập mã 6 số.
class DangNhap extends StatefulWidget {
  const DangNhap({super.key});

  static const ten = 'Đăng nhập';

  @override
  State<DangNhap> createState() => _DangNhapState();
}

class _DangNhapState extends State<DangNhap> {
  final _emailController = TextEditingController();
  final _maController = TextEditingController();

  /// Email đã gửi mã; null nghĩa là đang ở bước 1.
  String? _emailDaGui;
  String? _loiEmail;
  String? _loiMa;
  String? _cauMayChu;
  bool _dangXuLy = false;
  String? _thongBaoHetPhien;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Bị đưa về đây vì hết phiên thì nói rõ lý do, chỉ một lần.
    final phien = PhienScope.cua(context);
    if (phien.thongBaoHetPhien != null) {
      _thongBaoHetPhien = phien.thongBaoHetPhien;
      phien.xoaThongBaoHetPhien();
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _maController.dispose();
    super.dispose();
  }

  /// Lỗi của máy chủ: ưu tiên câu theo từng ô, không có thì câu chung của lỗi.
  String _cauLoi(ApiLoi loi, String truong) =>
      loi.fields[truong] ?? loi.message;

  Future<void> _guiMa() async {
    final email = _emailController.text.trim();
    if (!_dangEmail.hasMatch(email)) {
      setState(() => _loiEmail = 'Email chưa đúng dạng, bạn kiểm tra lại nhé.');
      return;
    }
    setState(() {
      _dangXuLy = true;
      _loiEmail = null;
      _thongBaoHetPhien = null;
    });
    final phien = PhienScope.cua(context);
    try {
      final cau = await phien.guiMa(email);
      if (!mounted) return;
      setState(() {
        _emailDaGui = email.toLowerCase();
        _cauMayChu = cau;
        _loiMa = null;
        _maController.clear();
      });
    } on ApiLoi catch (loi) {
      if (!mounted) return;
      // Giữ nguyên email đã gõ.
      setState(() => _loiEmail = _cauLoi(loi, 'email'));
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  Future<void> _dangNhap() async {
    final email = _emailDaGui;
    if (email == null) return;
    setState(() {
      _dangXuLy = true;
      _loiMa = null;
    });
    final phien = PhienScope.cua(context);
    try {
      await phien.dangNhap(email, _maController.text.trim());
      if (!mounted) return;
      // Mở từ danh sách màn phụ (đã có màn khác bên dưới) thì quay lại;
      // còn bình thường, giao diện tự chuyển sang Trang chủ khi phiên đổi.
      if (Navigator.canPop(context)) Navigator.pop(context);
    } on ApiLoi catch (loi) {
      if (!mounted) return;
      // Giữ nguyên mã đã gõ; báo lỗi ngay dưới ô.
      setState(() => _loiMa = _cauLoi(loi, 'code'));
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  void _doiEmail() {
    setState(() {
      _emailDaGui = null;
      _loiMa = null;
      _maController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final buoc2 = _emailDaGui != null;

    return Scaffold(
      appBar: Navigator.canPop(context)
          ? AppBar(title: const Text(DangNhap.ten))
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              24,
              24,
              24,
              24 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.local_cafe,
                    size: 56,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'CàPhê Go',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  Text(
                    'Đặt trước, lấy liền',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  if (_thongBaoHetPhien != null) ...[
                    Text(
                      _thongBaoHetPhien!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (!buoc2) ..._buoc1() else ..._buoc2(theme),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buoc1() {
    return [
      ONhap(
        nhan: 'Email',
        controller: _emailController,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.email],
        loi: _loiEmail,
        onChanged: (_) {
          if (_loiEmail != null) setState(() => _loiEmail = null);
        },
        onSubmitted: (_) {
          if (!_dangXuLy) _guiMa();
        },
      ),
      const SizedBox(height: 16),
      NutChinh(nhan: 'Gửi mã', onPressed: _guiMa, dangXuLy: _dangXuLy),
    ];
  }

  List<Widget> _buoc2(ThemeData theme) {
    return [
      Text(
        'Mã 6 số đã được gửi tới',
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium,
      ),
      Text(
        _emailDaGui!,
        textAlign: TextAlign.center,
        style: theme.textTheme.titleMedium,
      ),
      if (_cauMayChu != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            _cauMayChu!,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      const SizedBox(height: 16),
      ONhap(
        nhan: 'Mã 6 số',
        controller: _maController,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        maxLength: 6,
        loi: _loiMa,
        onChanged: (_) {
          if (_loiMa != null) setState(() => _loiMa = null);
        },
        onSubmitted: (_) {
          if (!_dangXuLy) _dangNhap();
        },
      ),
      const SizedBox(height: 16),
      NutChinh(nhan: 'Đăng nhập', onPressed: _dangNhap, dangXuLy: _dangXuLy),
      const SizedBox(height: 8),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton(
            onPressed: _dangXuLy ? null : _doiEmail,
            child: const Text('Đổi email'),
          ),
          TextButton(
            onPressed: _dangXuLy ? null : _guiLaiMa,
            child: const Text('Gửi lại mã'),
          ),
        ],
      ),
    ];
  }

  /// Xin mã mới cho cùng email (mã cũ hết hạn, hoặc bị hủy vì nhập sai nhiều lần).
  Future<void> _guiLaiMa() async {
    final email = _emailDaGui;
    if (email == null) return;
    setState(() {
      _dangXuLy = true;
      _loiMa = null;
    });
    final phien = PhienScope.cua(context);
    try {
      final cau = await phien.guiMa(email);
      if (!mounted) return;
      setState(() {
        _cauMayChu = cau;
        _maController.clear();
      });
    } on ApiLoi catch (loi) {
      if (!mounted) return;
      setState(() => _loiMa = _cauLoi(loi, 'email'));
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }
}
