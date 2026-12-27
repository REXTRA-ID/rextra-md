/// Bilangan bulat dengan titik ribuan: 5000 -> "5.000".
String thousands(int n) {
  final digits = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return out.toString();
}

/// Rupiah tanpa desimal dengan titik ribuan: 300000 -> "Rp300.000".
String rupiah(int amount) =>
    '${amount < 0 ? '-' : ''}Rp${thousands(amount.abs())}';
