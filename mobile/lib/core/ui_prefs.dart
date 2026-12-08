import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'format.dart';
import 'i18n.dart';

/// Vi tri menu tren ban web
enum MenuPos { left, right, top, bottom }

const menuPosLabels = {
  MenuPos.left: 'Bên trái',
  MenuPos.right: 'Bên phải',
  MenuPos.top: 'Phía trên',
  MenuPos.bottom: 'Phía dưới',
};

/// Bo mau: mau chinh (nut, muc dang chon), mau dam (thanh tieu de, nen menu), mau nhan
class Palette {
  final String key, name;
  final Color primary, navy, accent;
  const Palette(this.key, this.name, this.primary, this.navy, this.accent);
}

const palettes = [
  Palette('siam', 'Xanh Siam', Color(0xFF2A6DB4), Color(0xFF0F2540), Color(0xFF6FA9DB)),
  Palette('ocean', 'Xanh ngọc', Color(0xFF0F7C8C), Color(0xFF0B3A40), Color(0xFF5FC1CC)),
  Palette('forest', 'Xanh lá', Color(0xFF2E7D4F), Color(0xFF153826), Color(0xFF7CC39A)),
  Palette('sunrise', 'Cam bình minh', Color(0xFFD06A12), Color(0xFF3A2414), Color(0xFFF2B266)),
  Palette('violet', 'Tím', Color(0xFF6A4BB5), Color(0xFF241A45), Color(0xFFA993E0)),
  Palette('graphite', 'Xám than', Color(0xFF455A75), Color(0xFF1E2733), Color(0xFF93A4BA)),
];

final textScales = <double, String>{0.9: 'Nhỏ', 1.0: 'Vừa', 1.15: 'Lớn', 1.3: 'Rất lớn'};

/// Cau hinh giao dien cua nguoi dung, luu tren may (trinh duyet / dien thoai)
class UiPrefs extends ChangeNotifier {
  MenuPos menuPos = MenuPos.left;
  String paletteKey = 'siam';
  double textScale = 1.0;
  bool menuCollapsed = false;
  bool darkMenu = true;
  String lang = 'vi';

  Palette get palette => palettes.firstWhere((p) => p.key == paletteKey, orElse: () => palettes.first);

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    menuPos = MenuPos.values.firstWhere((e) => e.name == p.getString('ui.menuPos'), orElse: () => MenuPos.left);
    paletteKey = p.getString('ui.palette') ?? 'siam';
    textScale = p.getDouble('ui.textScale') ?? 1.0;
    if (!textScales.containsKey(textScale)) textScale = 1.0;
    menuCollapsed = p.getBool('ui.menuCollapsed') ?? false;
    darkMenu = p.getBool('ui.darkMenu') ?? true;
    lang = supportedLangs.containsKey(p.getString('ui.lang')) ? p.getString('ui.lang')! : 'vi';
    _apply();
    notifyListeners();
  }

  void _apply() {
    final pl = palette;
    AppColors.primary = pl.primary;
    AppColors.navy = pl.navy;
    AppColors.accent = pl.accent;
    appLang = lang;
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('ui.menuPos', menuPos.name);
    await p.setString('ui.palette', paletteKey);
    await p.setDouble('ui.textScale', textScale);
    await p.setBool('ui.menuCollapsed', menuCollapsed);
    await p.setBool('ui.darkMenu', darkMenu);
    await p.setString('ui.lang', lang);
  }

  void update({MenuPos? menuPos, String? paletteKey, double? textScale, bool? menuCollapsed, bool? darkMenu, String? lang}) {
    this.lang = lang ?? this.lang;
    this.menuPos = menuPos ?? this.menuPos;
    this.paletteKey = paletteKey ?? this.paletteKey;
    this.textScale = textScale ?? this.textScale;
    this.menuCollapsed = menuCollapsed ?? this.menuCollapsed;
    this.darkMenu = darkMenu ?? this.darkMenu;
    _apply();
    notifyListeners();
    _save();
  }

  void reset() => update(menuPos: MenuPos.left, paletteKey: 'siam', textScale: 1.0, menuCollapsed: false, darkMenu: true);
}
