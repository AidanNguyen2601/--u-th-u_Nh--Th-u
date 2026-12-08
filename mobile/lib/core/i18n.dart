import 'i18n_en.dart';

/// Ngon ngu hien tai: 'vi' (mac dinh) | 'en'. Doi qua UiPrefs.update(lang: ...)
String appLang = 'vi';

const supportedLangs = {'vi': 'Tiếng Việt', 'en': 'English'};

/// Cau trong ma nguon viet bang tieng Viet; .tr tra ban dich theo ngon ngu dang chon
/// (khong co ban dich thi giu nguyen tieng Viet).
extension Tr on String {
  String get tr => appLang == 'en' ? (enStrings[this] ?? this) : this;
}

/// Cau co tham so: trf('Duyệt cấp {0} · {1}', [level, code])
String trf(String template, List<Object?> args) {
  var s = template.tr;
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i] ?? ''}');
  }
  return s;
}

/// Ten giai doan GĐT1..5 (may chu gui tieng Viet)
const _stageEn = {1: 'Receive tender documents', 2: 'Technical take-off', 3: 'Bid preparation', 4: 'Approve and submit', 5: 'Post-bid'};
String stageLabel(dynamic n, String vi) => appLang == 'en' ? 'S$n · ${_stageEn[int.tryParse('$n')] ?? vi}' : 'GĐT$n · $vi';

/// Ten + mo ta bao cao chuan theo ma (may chu gui tieng Viet)
const _reportEn = {
  'OVERVIEW': ['Executive overview', 'Packages by stage, deadline flags, pipeline value, upcoming submissions'],
  'BID_GRID': ['Package details (grid)', 'Filter, pick columns; price and margin columns per permission'],
  'WIN_RATE': ['Win rate', 'By month, investor, method'],
  'STAGE_TIME': ['Processing time by stage', 'Average days per stage versus standard'],
  'APPROVAL_TIME': ['Approval time', 'By approval level, files waiting'],
  'WORKLOAD': ['Workload by person', 'Open, overdue and blocked tasks by person and unit'],
  'PRODUCTION_LOAD': ['Production load', 'Cage quantities of won packages by need month'],
  'PR_STATUS': ['Purchase request status', 'PRs by status, PRs failing Oracle sync'],
  'CAPABILITY_EXPIRY': ['Expiring capability documents', 'Certificates and papers expiring or expired'],
  'MONTHLY_ACTIVITY': ['Monthly bidding activity', 'New, submitted, won / lost packages and won value per month'],
  'INVESTOR_SUMMARY': ['Summary by investor', 'Packages, results, win rate, value per investor'],
  'REGION_PRODUCT': ['Summary by region and configuration', 'Packages, cage quantities, results by farming region and product'],
  'DEADLINE_SCHEDULE': ['Submission deadline schedule', 'Upcoming deadlines by week, overdue packages without result'],
};
String reportName(Map r) => appLang == 'en' ? (_reportEn[r['code']]?[0] ?? '${r['name']}') : '${r['name']}';
String reportDesc(Map r) => appLang == 'en' ? (_reportEn[r['code']]?[1] ?? '${r['description'] ?? ''}') : '${r['description'] ?? ''}';
