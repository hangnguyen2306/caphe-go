import 'package:material_ui/material_ui.dart';

import '../dinh_dang.dart';
import '../models/thuc_don.dart';
import '../theme.dart';

/// Thẻ món: ảnh (hoặc khối màu nếu chưa có ảnh), tên, giá. `onTap` để mở chi tiết món.
class TheMon extends StatelessWidget {
  const TheMon({super.key, required this.mon, this.onTap});

  final Mon mon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final khoiMau = Container(color: mauAnhCuaMon(mon.id));

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Ảnh chiếm phần chiều cao còn lại của thẻ.
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: double.infinity,
                    child: mon.anh == null
                        ? khoiMau
                        : Image.network(
                            mon.anh!,
                            fit: BoxFit.cover,
                            // Ảnh lỗi thì hiện khối màu, không làm hỏng thẻ.
                            errorBuilder: (_, _, _) => khoiMau,
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                mon.ten,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                dinhDangGia(mon.gia),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(
                  color: context.mauQuan.gia,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
