import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'config.dart';

const Color _mauXanh = Color(0xFF15803D);
const Color _mauDo = Color(0xFFB91C1C);

Future<bool> _goiHealth() async {
  try {
    final diaChi = Uri.parse('$apiBaseUrl/health');
    // Thư viện mạng của Dart không theo thiết lập cleartext của Android,
    // nên phải tự chặn: chỉ bản debug được gọi http.
    if (!kDebugMode && diaChi.scheme != 'https') return false;

    final traLoi = await http.get(diaChi).timeout(const Duration(seconds: 5));
    if (traLoi.statusCode != 200) return false;

    return switch (jsonDecode(traLoi.body)) {
      {'data': {'status': 'ok'}} => true,
      _ => false,
    };
  } catch (_) {
    // Mất mạng, quá giờ hay dữ liệu sai đều tính là chưa kết nối được.
    return false;
  }
}

/// Dòng trạng thái máy chủ ở chân màn hình.
class TrangThaiMayChu extends StatefulWidget {
  const TrangThaiMayChu({super.key});

  @override
  State<TrangThaiMayChu> createState() => _TrangThaiMayChuState();
}

class _TrangThaiMayChuState extends State<TrangThaiMayChu> {
  /// null nghĩa là đang kết nối.
  bool? _ketNoiDuoc;

  @override
  void initState() {
    super.initState();
    _kiemTra();
  }

  Future<void> _kiemTra() async {
    final ketQua = await _goiHealth();
    if (!mounted) return;
    setState(() => _ketNoiDuoc = ketQua);
  }

  void _thuLai() {
    setState(() => _ketNoiDuoc = null);
    _kiemTra();
  }

  @override
  Widget build(BuildContext context) {
    final (noiDung, mau) = switch (_ketNoiDuoc) {
      null => ('Đang kết nối máy chủ…', null),
      true => ('Máy chủ trả về: ok', _mauXanh),
      false => ('Chưa kết nối được máy chủ', _mauDo),
    };

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: SizedBox(
          width: double.infinity,
          // Wrap để nút tự xuống dòng khi màn hẹp hoặc chữ to.
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(noiDung, style: TextStyle(color: mau)),
              if (_ketNoiDuoc == false)
                TextButton(onPressed: _thuLai, child: const Text('Thử lại')),
            ],
          ),
        ),
      ),
    );
  }
}
