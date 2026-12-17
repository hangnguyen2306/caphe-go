import 'package:material_ui/material_ui.dart';

/// Khung tạm cho màn chưa làm: chỉ hiện tên màn. Bài sau thay bằng nội dung thật.
class KhungManTam extends StatelessWidget {
  const KhungManTam({super.key, required this.ten});

  final String ten;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(ten)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            ten,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
      ),
    );
  }
}
