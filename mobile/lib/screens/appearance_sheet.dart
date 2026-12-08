import '../core/i18n.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_mode.dart';
import '../core/format.dart';
import '../core/ui_prefs.dart';
import '../widgets/lang_switch.dart';

/// Cau hinh giao dien: vi tri menu, bo mau, nen menu, co chu. Doi la ap dung ngay, luu tren may nay.
Future<void> showAppearance(BuildContext context) => showDialog(context: context, builder: (_) => const _AppearanceDialog());

class _AppearanceDialog extends StatelessWidget {
  const _AppearanceDialog();

  @override
  Widget build(BuildContext context) {
    final ui = context.watch<UiPrefs>();
    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
        );
    return AlertDialog(
      title: Text('Giao diện'.tr),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            label('Ngôn ngữ'.tr),
            Wrap(spacing: 8, children: [
              for (final e in supportedLangs.entries)
                ChoiceChip(
                  avatar: FlagIcon(e.key, width: 20),
                  label: Text(e.value),
                  selected: ui.lang == e.key,
                  onSelected: (_) => ui.update(lang: e.key),
                ),
            ]),
            if (!kApprovalOnly) ...[
              label('Vị trí menu'.tr),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in menuPosLabels.entries)
                  ChoiceChip(
                    label: Text(e.value.tr),
                    avatar: Icon(_posIcon(e.key), size: 18),
                    selected: ui.menuPos == e.key,
                    onSelected: (_) => ui.update(menuPos: e.key),
                  ),
              ]),
              label('Nền menu'.tr),
              Wrap(spacing: 8, children: [
                ChoiceChip(label: Text('Tối'.tr), selected: ui.darkMenu, onSelected: (_) => ui.update(darkMenu: true)),
                ChoiceChip(label: Text('Sáng'.tr), selected: !ui.darkMenu, onSelected: (_) => ui.update(darkMenu: false)),
              ]),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Thu gọn menu (chỉ hiện biểu tượng)'.tr),
                value: ui.menuCollapsed,
                onChanged: (v) => ui.update(menuCollapsed: v),
              ),
            ],
            label('Tông màu'.tr),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final p in palettes)
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => ui.update(paletteKey: p.key),
                  child: Container(
                    width: 120,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: ui.paletteKey == p.key ? p.primary : AppColors.border, width: ui.paletteKey == p.key ? 2 : 1),
                    ),
                    child: Row(children: [
                      _swatch(p.navy),
                      _swatch(p.primary),
                      _swatch(p.accent),
                      const SizedBox(width: 6),
                      Expanded(child: Text(p.name.tr, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
                    ]),
                  ),
                ),
            ]),
            label('Cỡ chữ'.tr),
            Wrap(spacing: 8, children: [
              for (final e in textScales.entries)
                ChoiceChip(label: Text(e.value.tr), selected: ui.textScale == e.key, onSelected: (_) => ui.update(textScale: e.key)),
            ]),
            const SizedBox(height: 12),
            Text('Cấu hình được lưu trên thiết bị / trình duyệt này.'.tr, style: TextStyle(fontSize: 12, color: AppColors.text2)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: ui.reset, child: Text('Về mặc định'.tr)),
        FilledButton(onPressed: () => Navigator.pop(context), child: Text('Xong'.tr)),
      ],
    );
  }

  static Widget _swatch(Color c) => Container(
        width: 14,
        height: 14,
        margin: const EdgeInsets.only(right: 3),
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      );

  static IconData _posIcon(MenuPos p) => switch (p) {
        MenuPos.left => Icons.border_left,
        MenuPos.right => Icons.border_right,
        MenuPos.top => Icons.border_top,
        MenuPos.bottom => Icons.border_bottom,
      };
}
