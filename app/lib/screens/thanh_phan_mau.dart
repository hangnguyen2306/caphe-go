import 'package:material_ui/material_ui.dart';

import '../models/thuc_don.dart';
import '../widgets/man_loi.dart';
import '../widgets/man_trong.dart';
import '../widgets/nut_chinh.dart';
import '../widgets/o_nhap.dart';
import '../widgets/the_mon.dart';

const List<Mon> _monMau = [
  Mon(id: 4, ten: 'Cà phê sữa đá', gia: 29000),
  Mon(id: 7, ten: 'Trà đào cam sả', gia: 35000),
];

/// Màn xem thử các thành phần dùng chung (chỉ mở từ danh sách màn phụ ở Hồ sơ
/// trong bản chạy thử; không thuộc 12 màn của docs/dac-ta/man-hinh.md).
class ThanhPhanMau extends StatelessWidget {
  const ThanhPhanMau({super.key});

  static const ten = 'Thành phần dùng chung (xem thử)';

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleMedium;

    return Scaffold(
      appBar: AppBar(title: const Text(ten)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Thẻ món', style: titleStyle),
          const SizedBox(height: 8),
          SizedBox(
            height: 220,
            child: Row(
              children: [
                Expanded(child: TheMon(mon: _monMau[0])),
                const SizedBox(width: 12),
                Expanded(child: TheMon(mon: _monMau[1])),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('Nút chính', style: titleStyle),
          const SizedBox(height: 8),
          NutChinh(nhan: 'Đặt đơn', onPressed: () {}),
          const SizedBox(height: 8),
          const NutChinh(nhan: 'Đang xử lý', onPressed: null, dangXuLy: true),
          const SizedBox(height: 24),
          Text('Ô nhập', style: titleStyle),
          const SizedBox(height: 8),
          const ONhap(nhan: 'Email'),
          const SizedBox(height: 12),
          const ONhap(nhan: 'Mã 6 số', loi: 'Mã không đúng, bạn nhập lại nhé'),
          const SizedBox(height: 24),
          Text('Màn trống', style: titleStyle),
          const SizedBox(
            height: 220,
            child: ManTrong(
              tieuDe: 'Giỏ hàng trống',
              moTa: 'Chọn món ở Trang chủ để bỏ vào giỏ.',
              bieuTuong: Icons.shopping_cart_outlined,
            ),
          ),
          const SizedBox(height: 24),
          Text('Màn lỗi', style: titleStyle),
          SizedBox(height: 260, child: ManLoi(onThuLai: () {})),
        ],
      ),
    );
  }
}
