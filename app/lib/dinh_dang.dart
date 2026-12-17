/// Đổi số tiền (số nguyên đồng) thành chữ: 29000 thành "29.000 đ".
/// Chỉ để HIỂN THỊ số server trả về, app không tự tính tiền.
String dinhDangGia(int dong) {
  final chuSo = dong.abs().toString();
  final ketQua = StringBuffer(dong < 0 ? '-' : '');
  for (var i = 0; i < chuSo.length; i++) {
    // Cứ ba chữ số tính từ bên phải thì chèn một dấu chấm.
    if (i > 0 && (chuSo.length - i) % 3 == 0) ketQua.write('.');
    ketQua.write(chuSo[i]);
  }
  ketQua.write(' đ');
  return ketQua.toString();
}
