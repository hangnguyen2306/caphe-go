import 'package:ca_phe_go/dinh_dang.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('giá hiện dạng 29.000 đ', () {
    expect(dinhDangGia(29000), '29.000 đ');
    expect(dinhDangGia(0), '0 đ');
    expect(dinhDangGia(500), '500 đ');
    expect(dinhDangGia(1000), '1.000 đ');
    expect(dinhDangGia(1234567), '1.234.567 đ');
  });
}
