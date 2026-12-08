import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/nav.dart';

/// Kich ban nghiep vu: moi luong gom cac buoc theo thu tu; moi buoc ghi tai khoan nen dang nhap
/// va cac goi / PR dang dung dung buoc do (lay truc tiep tu du lieu) de bam vao mo thu.
/// Noi dung kich ban viet tieng Viet (chua dich).
class ScenariosScreen extends StatefulWidget {
  const ScenariosScreen({super.key});
  @override
  State<ScenariosScreen> createState() => _ScenariosScreenState();
}

/// Tai khoan demo (mat khau chung Siam@2026; tai khoan co MFA nhap ma 123456)
const demoAccounts = [
  ['nva', 'NV Ban đấu thầu', ''],
  ['bdhai', 'NV Ban đấu thầu · chỉ gói mình', ''],
  ['ttb', 'Trưởng Ban đấu thầu', 'MFA'],
  ['lvc', 'R&D', ''],
  ['pvd', 'Nhà máy', ''],
  ['dtha', 'Nhà máy · lọc vùng A, B, C', ''],
  ['hve', 'Vận tải', ''],
  ['ptlan', 'Mua hàng', ''],
  ['vtson', 'QA/QC', ''],
  ['giamdoc', 'Giám đốc', 'MFA'],
  ['chutich', 'Chủ tịch', 'MFA'],
  ['tcminh', 'Quản trị IT', 'MFA'],
];

/// Lien ket hanh dong trong 1 buoc: mo muc menu / bao cao / tao goi
class _Act {
  final String label;
  final String? page, report, open;
  const _Act(this.label, {this.page, this.report, this.open});
}

class _Step {
  final String title, who, text;
  final List<String> keys; // khoa mau tu /guide/samples
  final String? zone;
  final List<_Act> acts;
  const _Step(this.title, this.who, this.text, {this.keys = const [], this.zone, this.acts = const []});
}

class _Flow {
  final String title, summary;
  final IconData icon;
  final List<_Step> steps;
  const _Flow(this.title, this.icon, this.summary, this.steps);
}

const _flows = [
  _Flow('Khởi tạo gói và phân công (GĐT0)', Icons.post_add, 'NV Ban đấu thầu tạo gói → hệ thống sinh kế hoạch theo hạn chuẩn, tính lùi từ hạn nộp → Trưởng ban xác nhận phân công.', [
    _Step('Tạo gói thầu', 'nva', 'Gói thầu → Tạo gói: nhập tên, cấu hình, số lượng, chủ đầu tư, hình thức, vùng nuôi, hạn nộp; chọn người phụ trách; xem kế hoạch sinh sẵn rồi xác nhận.',
        acts: [_Act('Tạo gói mới', open: 'create'), _Act('Danh sách gói', page: 'bids')]),
    _Step('Trưởng ban xác nhận phân công', 'ttb', 'Mở gói chưa xác nhận phân công, kiểm tra người phụ trách và kế hoạch, bấm xác nhận. Gói do Trưởng ban tạo được xác nhận ngay.',
        keys: ['plan-pending'], zone: 'ke-hoach'),
  ]),
  _Flow('GĐT1 · Tiếp nhận HSMT và quyết định tham gia', Icons.inbox, 'NV tiếp nhận hồ sơ mời thầu → chấm phiếu đánh giá sơ bộ → Trưởng ban quyết định tham gia (sang GĐT2) hoặc không tham gia (đóng gói).', [
    _Step('Tiếp nhận HSMT', 'nva', 'Tải HSMT lên mục Tệp (khu GĐT1), ghi điều khoản pháp lý, thời hạn bảo hành yêu cầu.', keys: ['g1-moi'], zone: 'gdt1'),
    _Step('Đánh giá sơ bộ', 'nva', 'Bấm "Đánh giá sơ bộ": đánh dấu tiêu chí đạt; hệ thống tính điểm, chặn nếu trượt tiêu chí bắt buộc và đưa khuyến nghị.', keys: ['g1-sobo'], zone: 'gdt1'),
    _Step('Quyết định tham gia', 'ttb', 'Trưởng ban xem điểm sơ bộ, quyết định tham gia (gói sang GĐT2) hoặc không tham gia (ghi lý do). NV không có quyền quyết định.', keys: ['g1-quyet'], zone: 'gdt1'),
    _Step('Không tham gia / đóng gói', '—', 'Gói đóng có lý do, toàn bộ việc còn mở chuyển "Bỏ qua"; vẫn tra cứu được trong báo cáo.', keys: ['dong'], zone: 'tongquan'),
  ]),
  _Flow('GĐT2 · Bóc tách kỹ thuật', Icons.engineering, 'NV gửi yêu cầu tới 3 đơn vị (R&D, Nhà máy, Vận tải) → từng đơn vị gửi kết quả trên thẻ của mình → NV chốt từng thẻ. Đủ 3 thẻ chốt thì sang GĐT3.', [
    _Step('Gửi yêu cầu bóc tách', 'nva', 'Trên từng thẻ đơn vị chưa gửi, bấm "Gửi yêu cầu", chọn người nhận và hạn trả kết quả.', keys: ['card-vt-CHUA', 'card-nm-CHUA'], zone: 'gdt2'),
    _Step('R&D gửi bản vẽ, BOM', 'lvc', 'R&D nhập số bản vẽ, tổng khối lượng, BOM (mỗi dòng: mã;tên vật tư;ĐVT;số lượng) rồi gửi. Nhà máy không gửi được thẻ R&D.', keys: ['card-rd-DANG'], zone: 'gdt2'),
    _Step('Nhà máy gửi công suất', 'pvd', 'Nhập công suất (lồng/ngày), số ca, số ngày sản xuất, dự phòng. Công suất × số ngày phải đủ số lượng gói.', keys: ['card-nm-DANG'], zone: 'gdt2'),
    _Step('Vận tải gửi phương án', 'hve', 'Nhập số xe, số chuyến, quãng đường, số ngày vận chuyển, ghi chú loại xe / tuyến.', keys: ['card-vt-DANG'], zone: 'gdt2'),
    _Step('NV chốt kết quả từng thẻ', 'nva', 'Thẻ ở trạng thái "Chờ chốt": NV kiểm tra, bấm chốt hoặc mở lại kèm lý do.', keys: ['card-rd-CHO', 'card-nm-CHO', 'card-vt-CHO'], zone: 'gdt2'),
  ]),
  _Flow('GĐT3 · Lập hồ sơ dự thầu', Icons.description, 'NV lập năng lực, kỹ thuật, bảng giá → lập chi phí, hệ thống tính biên lợi nhuận → Trưởng ban xác nhận hiệu quả → NV trình duyệt.', [
    _Step('Lập năng lực, kỹ thuật, bảng giá', 'nva', 'Tải hồ sơ năng lực, kỹ thuật ở mục Tệp; bấm "Lập / sửa giá" để nhập hạng mục và đơn giá, lưu phiên bản.', keys: ['g3-lap'], zone: 'gdt3'),
    _Step('Xác nhận hiệu quả kinh doanh', 'ttb', 'Xem chi phí 8 nhóm, biên lợi nhuận so với ngưỡng (mặc định 12%). Biên dưới ngưỡng bắt buộc giải trình. Bấm xác nhận.', keys: ['g3-hq'], zone: 'gdt3-hq'),
    _Step('Trình duyệt', 'nva', 'Đủ năng lực, kỹ thuật, giá đã khóa và hiệu quả đã xác nhận thì bấm "Trình duyệt"; hệ thống tạo chuỗi duyệt theo giá trị gói.', keys: ['g3-du'], zone: 'gdt3'),
  ]),
  _Flow('GĐT4 · Duyệt 4 cấp và nộp thầu', Icons.task_alt, 'Chuỗi duyệt theo giá trị: dưới 1 tỷ chỉ cấp 2 (Trưởng ban); 1–3 tỷ thêm cấp 3 (Giám đốc); từ 3 tỷ thêm cấp 4 (Chủ tịch). Duyệt đủ thì NV nộp thầu và ghi kết quả.', [
    _Step('Trưởng ban duyệt cấp 2', 'ttb', 'Vào "Phê duyệt" → "Chờ tôi duyệt", xem hồ sơ và hiệu quả, bấm Duyệt hoặc Trả lại (bắt buộc ghi ý kiến).', keys: ['g4-c2'], zone: 'gdt4', acts: [_Act('Mở Phê duyệt', page: 'approvals')]),
    _Step('Giám đốc duyệt cấp 3', 'giamdoc', 'Gói từ 1 tỷ. Có thể duyệt ngay trên app điện thoại.', keys: ['g4-c3'], zone: 'gdt4', acts: [_Act('Mở Phê duyệt', page: 'approvals')]),
    _Step('Chủ tịch duyệt cấp 4', 'chutich', 'Gói từ 3 tỷ hoặc đấu thầu quốc tế.', keys: ['g4-c4'], zone: 'gdt4', acts: [_Act('Mở Phê duyệt', page: 'approvals')]),
    _Step('Bị trả lại: sửa và trình lại', 'nva', 'Đọc ý kiến người trả lại, sửa giá / chi phí, Trưởng ban xác nhận lại hiệu quả rồi trình vòng mới.', keys: ['g4-tra'], zone: 'gdt4'),
    _Step('Nộp thầu', 'nva', 'Duyệt đủ cấp: bấm "Ghi nhận đã nộp", nhập ngày nộp, hình thức nộp.', keys: ['g4-nop'], zone: 'gdt4'),
    _Step('Ghi kết quả', 'nva', 'Có kết quả: ghi trúng (giá trúng) hoặc không trúng (lý do, giá nhà thầu trúng).', keys: ['g4-danop'], zone: 'gdt4'),
  ]),
  _Flow('GĐT5 · Sau thầu', Icons.workspace_premium, 'Trúng thầu: 8 bước từ xác nhận trúng, thương thảo, ký hợp đồng, sản xuất, giao hàng, nghiệm thu đến đánh giá sau thầu. Không trúng: phân tích lý do, bài học.', [
    _Step('Xác nhận trúng, thương thảo', 'nva', 'Bước 5.1–5.2: ghi giá trúng, số vòng thương thảo, giá chốt.', keys: ['g5-tt', 'g5-ky'], zone: 'gdt5'),
    _Step('Ký hợp đồng, bàn giao', 'nva', 'Bước 5.3–5.4: số hợp đồng, giá trị, bảo đảm thực hiện; bàn giao hồ sơ cho Nhà máy, Vận tải, QA/QC.', keys: ['g5-kh'], zone: 'gdt5'),
    _Step('Sản xuất, giao hàng', 'pvd', 'Bước 5.5–5.6: kế hoạch sản xuất (ngày bắt đầu, kết thúc), số đợt giao, theo dõi đợt đã giao.', keys: ['g5-giao'], zone: 'gdt5', acts: [_Act('Báo cáo tải sản xuất', report: 'PRODUCTION_LOAD')]),
    _Step('Nghiệm thu', 'vtson', 'Bước 5.7: ngày nghiệm thu, số chứng chỉ chất lượng, thời hạn bảo hành.', keys: ['g5-nt'], zone: 'gdt5'),
    _Step('Đánh giá sau thầu', 'ttb', 'Bước 5.8: chi phí thực tế, bài học. Xong bước này gói hoàn tất.', keys: ['g5-dg', 'g5-xong'], zone: 'gdt5'),
    _Step('Không trúng: phân tích', 'nva', 'Ghi lý do (kỹ thuật, giá, năng lực, hủy thầu), nhà thầu trúng, giá của họ, bài học.', keys: ['truot-cho', 'truot'], zone: 'gdt4', acts: [_Act('Báo cáo tỷ lệ trúng', report: 'WIN_RATE')]),
  ]),
  _Flow('Mua hàng PR và Oracle', Icons.inventory_2, 'Mua hàng lập PR từ BOM R&D đã chốt → xuất tệp cho Oracle → cập nhật phản hồi (đã duyệt / lỗi / bị từ chối) → xử lý PR lỗi.', [
    _Step('Lập PR từ BOM đã chốt', 'ptlan', 'Mua hàng PR → Lập PR: chọn gói đã chốt BOM, nhập ngày cần hàng; dòng vật tư lấy sẵn từ BOM.', keys: ['pr-NHAP'], acts: [_Act('Mở Mua hàng PR', page: 'pr')]),
    _Step('Xuất tệp Oracle', 'ptlan', 'Chọn các PR nháp, bấm xuất tệp Oracle; PR chuyển "Đã gửi" chờ phản hồi.', keys: ['pr-DA_GUI']),
    _Step('Xử lý PR lỗi / bị từ chối', 'ptlan', 'Đọc thông báo lỗi, sửa dòng sai, gửi lại.', keys: ['pr-LOI', 'pr-TU_CHOI']),
    _Step('PR đã duyệt', 'ptlan', 'Ghi mã yêu cầu Oracle; theo dõi trong báo cáo Tình trạng PR.', keys: ['pr-DA_DUYET'], acts: [_Act('Báo cáo tình trạng PR', report: 'PR_STATUS')]),
  ]),
  _Flow('Theo dõi việc và hạn', Icons.alarm, 'Mỗi người có danh sách việc đến lượt mình; gói quá hạn giai đoạn được gắn cờ, thông báo đẩy tới người liên quan.', [
    _Step('Việc của tôi', 'nva', 'Tab "Đang đến lượt tôi": gói mình đang giữ việc. Tab "Kế hoạch của tôi": mọi việc được giao, trễ, bị chặn.', acts: [_Act('Mở Việc của tôi', page: 'tasks')]),
    _Step('Gói quá hạn giai đoạn', 'ttb', 'Cờ đỏ "Quá hạn" trên danh sách gói và dashboard; mở gói để xem ai đang giữ việc.', keys: ['stage-late'], zone: 'tongquan', acts: [_Act('Mở Dashboard', page: 'dashboard')]),
    _Step('Lịch hạn nộp', 'ttb', 'Báo cáo lịch hạn nộp theo tuần, gói quá hạn nộp chưa có kết quả.', acts: [_Act('Báo cáo lịch hạn nộp', report: 'DEADLINE_SCHEDULE')]),
  ]),
  _Flow('Thư viện hồ sơ năng lực', Icons.verified, 'QA/QC quản lý chứng chỉ, giấy tờ pháp lý, hợp đồng tương tự, tài chính, nhân sự; hệ thống cảnh báo hồ sơ sắp hết hạn.', [
    _Step('Cập nhật hồ sơ năng lực', 'vtson', 'Thư viện → thêm / sửa hồ sơ: mã, tên, nhóm, nơi cấp, ngày cấp, ngày hết hạn.', acts: [_Act('Mở Thư viện', page: 'library')]),
    _Step('Theo dõi hồ sơ sắp hết hạn', 'vtson', 'Báo cáo hồ sơ sắp / đã hết hạn trong N ngày tới.', acts: [_Act('Báo cáo hồ sơ hết hạn', report: 'CAPABILITY_EXPIRY')]),
  ]),
  _Flow('Dashboard và báo cáo', Icons.bar_chart, 'Lãnh đạo xem dashboard và 13 báo cáo chuẩn; xuất Excel / PDF / CSV theo quyền. Cột giá, hiệu quả tự ẩn với vai không có quyền khu Giá.', [
    _Step('Xem dashboard', 'giamdoc', 'Chỉ số chính, gói theo giai đoạn, kết quả 12 tháng, hạn nộp sắp tới.', acts: [_Act('Mở Dashboard', page: 'dashboard')]),
    _Step('Báo cáo chuẩn', 'giamdoc', 'Mở báo cáo, lọc theo vùng, chủ đầu tư, hình thức, khoảng ngày hạn nộp; xuất file.', acts: [
      _Act('Tổng quan lãnh đạo', report: 'OVERVIEW'),
      _Act('Hoạt động theo tháng', report: 'MONTHLY_ACTIVITY'),
      _Act('Theo chủ đầu tư', report: 'INVESTOR_SUMMARY'),
      _Act('Chi tiết gói (lưới)', report: 'BID_GRID'),
    ]),
    _Step('So sánh quyền xem', 'pvd', 'Đăng nhập Nhà máy: báo cáo vùng nuôi không có cột giá trị; R&D không xem báo cáo tổng hợp.', acts: [_Act('Theo vùng nuôi và cấu hình', report: 'REGION_PRODUCT')]),
  ]),
  _Flow('Phân quyền và vùng dữ liệu', Icons.admin_panel_settings, 'Phân quyền 3 lớp: theo chức năng (vai × khu), theo vùng dữ liệu (tất cả / phòng ban / chỉ gói mình, lọc vùng, chủ đầu tư, hình thức) và theo báo cáo (không / xem / xuất).', [
    _Step('Quản trị người dùng, vai', 'tcminh', 'Tạo tài khoản (mật khẩu tạm), khóa / mở, đặt vùng dữ liệu riêng; sửa vai, sao chép quyền. Quản trị IT không xem nội dung gói.', acts: [_Act('Mở Quản trị', page: 'admin')]),
    _Step('Thử vùng "chỉ gói mình"', 'bdhai', 'Đăng nhập bdhai: chỉ thấy gói mình phụ trách / tham gia; mở gói ngoài phạm vi bị chặn.', acts: [_Act('Danh sách gói', page: 'bids')]),
    _Step('Thử lọc vùng nuôi', 'dtha', 'Đăng nhập dtha: chỉ thấy gói vùng A, B, C và gói mình tham gia.', acts: [_Act('Danh sách gói', page: 'bids')]),
  ]),
  _Flow('App điện thoại phê duyệt', Icons.phone_android, 'App Android / iOS chỉ dùng để phê duyệt: danh sách chờ tôi duyệt, xem hồ sơ (chỉ xem), Duyệt / Trả lại, thông báo.', [
    _Step('Duyệt trên điện thoại', 'giamdoc', 'Cài APK, nhập địa chỉ máy chủ ở màn đăng nhập, đăng nhập bằng tài khoản có quyền duyệt. Tài khoản không có quyền duyệt sẽ được báo dùng bản web.', keys: ['g4-c3', 'g4-c4']),
  ]),
];

class _ScenariosScreenState extends State<ScenariosScreen> {
  Map<String, dynamic>? _samples;
  Object? _err;
  final _scroll = ScrollController();
  final _keys = List.generate(_flows.length, (_) => GlobalKey());
  int _sel = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.I.get('/guide/samples');
      if (mounted) setState(() => _samples = Map<String, dynamic>.from(r['samples'] ?? {}));
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  void _go(int i) {
    setState(() => _sel = i);
    final c = _keys[i].currentContext;
    if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 350), alignment: 0.02);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    final content = ListView(controller: _scroll, padding: const EdgeInsets.all(16), children: [
      _intro(),
      const SizedBox(height: 12),
      for (var i = 0; i < _flows.length; i++) Padding(key: _keys[i], padding: const EdgeInsets.only(bottom: 16), child: _flowCard(i, _flows[i])),
    ]);
    if (!wide) return content;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 300,
        margin: const EdgeInsets.fromLTRB(16, 16, 0, 16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
        child: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
          for (var i = 0; i < _flows.length; i++)
            ListTile(
              dense: true,
              selected: i == _sel,
              selectedTileColor: AppColors.primary.withValues(alpha: 0.08),
              leading: Icon(_flows[i].icon, size: 20),
              title: Text('${i + 1}. ${_flows[i].title}', style: const TextStyle(fontSize: 14)),
              onTap: () => _go(i),
            ),
        ]),
      ),
      Expanded(child: content),
    ]);
  }

  Widget _intro() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          'Mỗi luồng gồm các bước theo thứ tự; nhãn cạnh tên bước là tài khoản nên đăng nhập để làm bước đó '
          '(mật khẩu chung Siam@2026; tài khoản có MFA nhập mã 123456). Bấm vào mã gói để mở gói đang ở đúng bước — '
          'danh sách lấy trực tiếp từ dữ liệu, trong vùng dữ liệu của tài khoản bạn đang dùng.',
          style: const TextStyle(color: AppColors.text2, fontSize: 14, height: 1.5),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final a in demoAccounts)
            Tooltip(
              message: a[2] == 'MFA' ? 'Có xác thực hai lớp: mã 123456' : '',
              child: Chip(
                visualDensity: VisualDensity.compact,
                avatar: Icon(Icons.person, size: 16, color: AppColors.primary),
                label: Text('${a[0]} · ${a[1]}${a[2] == 'MFA' ? ' · MFA' : ''}', style: const TextStyle(fontSize: 12)),
              ),
            ),
        ]),
        if (_err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('$_err', style: const TextStyle(color: AppColors.danger))),
      ]);

  Widget _flowCard(int idx, _Flow f) => Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                child: Icon(f.icon, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text('${idx + 1}. ${f.title}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.navy))),
            ]),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(f.summary, style: const TextStyle(color: AppColors.text2, height: 1.45)),
          ),
          for (var i = 0; i < f.steps.length; i++) _step(i + 1, f.steps[i], last: i == f.steps.length - 1),
          const SizedBox(height: 10),
        ]),
      );

  Widget _step(int n, _Step s, {required bool last}) {
    final acc = demoAccounts.where((a) => a[0] == s.who).firstOrNull;
    final samples = <Map<String, dynamic>>[
      for (final k in s.keys) ...List<Map<String, dynamic>>.from(_samples?[k] ?? const []),
    ];
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 56,
          child: Column(children: [
            const SizedBox(height: 12),
            CircleAvatar(radius: 14, backgroundColor: AppColors.primary, child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700))),
            if (!last) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 4), color: AppColors.primary.withValues(alpha: 0.25))),
          ]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 12, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                Text(s.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                  child: Text(acc == null ? s.who : '${acc[0]} (${acc[1]})', style: TextStyle(fontSize: 12, color: AppColors.primary)),
                ),
              ]),
              const SizedBox(height: 4),
              Text(s.text, style: const TextStyle(height: 1.45)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in samples)
                  m['bidCode'] != null || '${m['code']}'.startsWith('PR-')
                      ? LinkChip('${m['code']}', sub: '${m['name']}', icon: Icons.inventory_2_outlined, onTap: () => openPage(context, 'pr'))
                      : LinkChip('${m['code']}', sub: '${m['name']}', onTap: () => openBid(context, '${m['code']}', zone: s.zone)),
                for (final a in s.acts)
                  LinkChip(a.label, icon: Icons.open_in_new, onTap: () {
                    if (a.page != null) openPage(context, a.page!);
                    if (a.report != null) openReport(context, a.report!);
                    if (a.open == 'create') openCreateBid(context);
                  }),
                if (s.keys.isNotEmpty && samples.isEmpty && _samples != null)
                  Text('Chưa có gói nào ở bước này trong vùng dữ liệu của bạn', style: const TextStyle(fontSize: 12, color: AppColors.text2)),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}
