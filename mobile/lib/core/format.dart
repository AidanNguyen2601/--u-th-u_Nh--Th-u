import 'i18n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Mau thuong hieu Siam (prototype: xanh #2A6DB4, navy #0F2540).
/// primary/navy/accent doi theo bo mau nguoi dung chon (xem core/ui_prefs.dart)
class AppColors {
  static Color primary = const Color(0xFF2A6DB4);
  static Color navy = const Color(0xFF0F2540);
  static Color accent = const Color(0xFF6FA9DB);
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
  return trf('{0} đ', [_money.format(n)]);
}

/// Ty dong / trieu dong de doc nhanh
String fmtMoneyShort(dynamic v) {
  final n = v is num ? v : num.tryParse('${v ?? ''}');
  if (n == null) return '—';
  if (n.abs() >= 1e9) return trf('{0} tỷ', [(n / 1e9).toStringAsFixed(2).replaceAll('.', ',')]);
  if (n.abs() >= 1e6) return trf('{0} triệu', [(n / 1e6).toStringAsFixed(0)]);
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

Map<String, String> get roleNames => {
  'nv': 'NV Ban đấu thầu'.tr,
  'tb': 'Trưởng Ban đấu thầu'.tr,
  'rd': 'R&D',
  'nm': 'Nhà máy'.tr,
  'vt': 'Vận tải'.tr,
  'mh': 'Mua hàng'.tr,
  'qc': 'QA/QC',
  'gd': 'Giám đốc'.tr,
  'ct': 'Chủ tịch'.tr,
  'it': 'Quản trị IT'.tr,
};

Map<String, String> get scopeNames => {
  'ALL': 'Tất cả gói'.tr,
  'DEPT': 'Gói của phòng ban'.tr,
  'OWN': 'Chỉ gói mình phụ trách / tham gia'.tr,
  'NONE': 'Không xem gói'.tr,
};

Map<String, String> get levelNames => {'NONE': 'Không'.tr, 'VIEW': 'Xem'.tr, 'EDIT': 'Sửa'.tr, 'EXPORT': 'Xuất'.tr};
