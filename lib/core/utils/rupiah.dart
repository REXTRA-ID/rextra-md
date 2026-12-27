/// Rupiah tanpa desimal dengan titik ribuan: 300000 -> "Rp300.000".
String rupiah(int amount) {
  final digits = amount.abs().toString();
  final out = StringBuffer(amount < 0 ? '-Rp' : 'Rp');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return out.toString();
}
