import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Mau thuong hieu Siam (prototype: xanh #2A6DB4, navy #0F2540)
class AppColors {
  static const primary = Color(0xFF2A6DB4);
  static const navy = Color(0xFF0F2540);
  static const accent = Color(0xFF6FA9DB);
  static const bg = Color(0xFFF1F4F8);
  static const border = Color(0xFFE4E9EF);
  static const text2 = Color(0xFF4D5D73);
  static const success = Color(0xFF1C7A52);
  static const successBg = Color(0xFFE0F2E9);
  static const warning = Color(0xFF8F5A00);
  static const warningBg = Color(0xFFFDEFD0);
  static const danger = Color(0xFFB23A26);
  static const dangerBg = Color(0xFFFBE4DE);
  static const info = Color(0xFF225A98);
  static const infoBg = Color(0xFFE1EDF9);
}

class Tone {
  final Color fg, bg;
  const Tone(this.fg, this.bg);
  static Tone of(String? t) {
    switch (t) {
      case 'success':
        return const Tone(AppColors.success, AppColors.successBg);
      case 'warning':
        return const Tone(AppColors.warning, AppColors.warningBg);
      case 'danger':
        return const Tone(AppColors.danger, AppColors.dangerBg);
      case 'info':
        return const Tone(AppColors.info, AppColors.infoBg);
      default:
        return const Tone(AppColors.text2, Color(0xFFEDF1F5));
    }
  }
}

final _money = NumberFormat.decimalPattern('vi_VN');
final _dmy = DateFormat('dd/MM/yyyy');
final _dmyhm = DateFormat('dd/MM/yyyy HH:mm');

String fmtMoney(dynamic v) {
  if (v == null) return '—';
  final n = v is num ? v : num.tryParse('$v');
  if (n == null) return '$v';
  return '${_money.format(n)} đ';
}

/// Ty dong / trieu dong de doc nhanh
String fmtMoneyShort(dynamic v) {
  final n = v is num ? v : num.tryParse('${v ?? ''}');
  if (n == null) return '—';
  if (n.abs() >= 1e9) return '${(n / 1e9).toStringAsFixed(2).replaceAll('.', ',')} tỷ';
  if (n.abs() >= 1e6) return '${(n / 1e6).toStringAsFixed(0)} triệu';
  return fmtMoney(n);
}

String fmtNum(dynamic v) {
  if (v == null) return '—';
  final n = v is num ? v : num.tryParse('$v');
  return n == null ? '$v' : _money.format(n);
}

String fmtDate(dynamic v) {
  if (v == null || '$v'.isEmpty) return '—';
  final d = DateTime.tryParse('$v');
  return d == null ? '$v' : _dmy.format(d.toLocal());
}

String fmtDateTime(dynamic v) {
  if (v == null) return '—';
  final d = DateTime.tryParse('$v');
  return d == null ? '$v' : _dmyhm.format(d.toLocal());
}

String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

String fmtCell(dynamic v, String type) {
  if (v == null) return '';
  switch (type) {
    case 'money':
      return v is num ? _money.format(v) : '$v';
    case 'num':
      return v is num ? _money.format(v) : '$v';
    case 'pct':
      return v is num ? '${v.toStringAsFixed(1).replaceAll('.', ',')}%' : '$v';
    case 'date':
      return fmtDate(v);
    default:
      return '$v';
  }
}

const roleNames = {
  'nv': 'NV Ban đấu thầu',
  'tb': 'Trưởng Ban đấu thầu',
  'rd': 'R&D',
  'nm': 'Nhà máy',
  'vt': 'Vận tải',
  'mh': 'Mua hàng',
  'qc': 'QA/QC',
  'gd': 'Giám đốc',
  'ct': 'Chủ tịch',
  'it': 'Quản trị IT',
};

const scopeNames = {
  'ALL': 'Tất cả gói',
  'DEPT': 'Gói của phòng ban',
  'OWN': 'Chỉ gói mình phụ trách / tham gia',
  'NONE': 'Không xem gói',
};

const levelNames = {'NONE': 'Không', 'VIEW': 'Xem', 'EDIT': 'Sửa', 'EXPORT': 'Xuất'};
