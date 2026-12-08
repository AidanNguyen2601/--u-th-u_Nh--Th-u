-- =====================================================================
-- Du lieu tham chieu: phong ban, vai tro, ma tran quyen, bao cao, danh muc, cau hinh
-- Theo prototype SIAM UX v1 (ma tran ROLES-2026-12-07, CR-001, CR-002)
-- =====================================================================

insert into department(code, name, head_name, note) values
 ('BDT',  'Ban đấu thầu',        'Trần Thị Bình',   'Đầu mối toàn bộ gói thầu'),
 ('RD',   'R&D',                 'Lê Văn Cường',    'Bóc tách bản vẽ, BOM'),
 ('NM',   'Nhà máy',             'Phạm Văn Dũng',   'Công suất, thời gian sản xuất'),
 ('VT',   'Vận tải',             'Hoàng Văn Em',    'Phương án vận chuyển'),
 ('MH',   'Mua hàng',            'Phan Thị Lan',    'Lập PR, đồng bộ Oracle Fusion'),
 ('QC',   'QA/QC',               'Vũ Thanh Sơn',    'Chứng chỉ, nghiệm thu'),
 ('BGD',  'Ban giám đốc',        'Đỗ Hải Nam',      'Duyệt cấp 3'),
 ('HDQT', 'Hội đồng quản trị',   'Ngô Quang Phong', 'Duyệt cấp 4'),
 ('CNTT', 'Công nghệ thông tin', 'Trịnh Công Minh', 'Quản trị IT: người dùng, quyền, danh mục');

-- sort = vi tri trong chuoi ma tran 10 ky tu
insert into app_role(code, name, description, system, data_scope, home_route, sort) values
 ('nv', 'NV Ban đấu thầu',     'Lập, theo dõi gói thầu được giao',       true, 'ALL',  'tasks', 1),
 ('tb', 'Trưởng Ban đấu thầu', 'Phân công, quyết định tham gia, duyệt cấp 2', true, 'ALL', 'tasks', 2),
 ('rd', 'R&D',                 'Bóc tách bản vẽ, BOM',                   true, 'ALL',  'tasks', 3),
 ('nm', 'Nhà máy',             'Công suất, kế hoạch sản xuất',           true, 'ALL',  'tasks', 4),
 ('vt', 'Vận tải',             'Phương án vận chuyển, giao hàng',        true, 'ALL',  'tasks', 5),
 ('mh', 'Mua hàng',            'Lập PR, xuất tệp Oracle',                true, 'ALL',  'pr',    6),
 ('qc', 'QA/QC',               'Năng lực, kỹ thuật, chứng chỉ, nghiệm thu', true, 'ALL', 'tasks', 7),
 ('gd', 'Giám đốc',            'Duyệt cấp 3, xem báo cáo',               true, 'ALL',  'tasks', 8),
 ('ct', 'Chủ tịch',            'Duyệt cấp 4 (gói từ 3 tỷ)',              true, 'ALL',  'tasks', 9),
 ('it', 'Quản trị IT',         'Quản trị người dùng, quyền, danh mục; không xem nội dung gói', true, 'NONE', 'admin', 10);

insert into perm_resource(code, grp, label, hint, sensitive, locked_roles, sort) values
 ('tongquan',  'AREA', 'Tổng quan', 'Thông tin gói', false, 'it', 1),
 ('ke-hoach',  'AREA', 'Tổng quan · Kế hoạch và phân công', 'Việc, người tham gia, hạn, tiến độ', false, 'it', 2),
 ('gdt1',      'AREA', 'GĐT1 · Tiếp nhận HSMT', 'HSMT, đánh giá sơ bộ, quyết định tham gia', false, 'it', 3),
 ('gdt2-rnd',  'AREA', 'GĐT2 · Thẻ R&D', 'Bản vẽ, BOM', false, 'it', 4),
 ('gdt2-nm',   'AREA', 'GĐT2 · Thẻ Nhà máy', 'Công suất, số ca, số ngày', false, 'it', 5),
 ('gdt2-vt',   'AREA', 'GĐT2 · Thẻ Vận tải', 'Phương án vận chuyển', false, 'it', 6),
 ('gdt3-nl',   'AREA', 'GĐT3 · Năng lực', 'Hồ sơ năng lực, hợp đồng tương tự', false, 'it', 7),
 ('gdt3-kt',   'AREA', 'GĐT3 · Kỹ thuật', 'Đề xuất kỹ thuật', false, 'it', 8),
 ('gdt3-gia',  'AREA', 'GĐT3 · Giá', 'Bảng giá dự thầu (nhạy cảm)', true, 'rd,nm,vt,qc,mh,it', 9),
 ('gdt3-hq',   'AREA', 'GĐT3 · Hiệu quả kinh doanh', 'Chi phí, lợi nhuận, biên, giá sàn (nội bộ, nhạy cảm)', true, 'rd,nm,vt,qc,mh,it', 10),
 ('gdt4',      'AREA', 'GĐT4 · Duyệt và nộp', 'Chuỗi duyệt 4 cấp, nộp thầu, kết quả', false, 'it', 11),
 ('gdt5-hd',   'AREA', 'GĐT5 · Kết quả, hợp đồng', 'Thương thảo, hợp đồng, bảo đảm', false, 'it', 12),
 ('gdt5-sx',   'AREA', 'GĐT5 · Kế hoạch sản xuất', 'Lịch đúc phao', false, 'it', 13),
 ('gdt5-gh',   'AREA', 'GĐT5 · Giao hàng', 'Kế hoạch giao, theo dõi đợt giao', false, 'it', 14),
 ('gdt5-nt',   'AREA', 'GĐT5 · Nghiệm thu', 'Biên bản, chứng chỉ chất lượng, bảo hành', false, 'it', 15),
 ('gdt5-dg',   'AREA', 'GĐT5 · Đánh giá sau thầu', 'Chi phí thực tế, bài học', false, 'it', 16),
 ('pr',        'AREA', 'Mua hàng (PR) của gói', 'Lập PR, xuất tệp, theo dõi Oracle', false, 'it', 17),
 ('pr-price',  'AREA', 'Đơn giá trên PR', 'Xem đơn giá, thành tiền của PR', true, 'it', 18),
 ('p-tasks',     'PAGE', 'Việc của tôi', '', false, '', 30),
 ('p-bids',      'PAGE', 'Gói thầu (danh sách)', 'Sửa = được tạo gói mới', false, 'it', 31),
 ('p-approvals', 'PAGE', 'Phê duyệt', '', false, 'it', 32),
 ('p-pr',        'PAGE', 'Mua hàng PR', '', false, 'it', 33),
 ('p-library',   'PAGE', 'Thư viện', '', false, '', 34),
 ('p-admin',     'PAGE', 'Quản trị', 'Người dùng, quyền, danh mục, quy trình, nhật ký', false, '', 35);

-- Ma tran: thu tu nv tb rd nm vt mh qc gd ct it ; e = Sua, v = Xem, n = Khong
insert into role_permission(role_id, resource_code, level)
select r.id, m.code,
       case substr(m.s, r.sort, 1) when 'e' then 'EDIT' when 'v' then 'VIEW' else 'NONE' end
from (values
  ('tongquan',    'eevvvvvvvn'),
  ('ke-hoach',    'eevvvvvvvn'),
  ('gdt1',        'eevvvnvvvn'),
  ('gdt2-rnd',    'eeevvvnvvn'),
  ('gdt2-nm',     'eevevnnvvn'),
  ('gdt2-vt',     'eevvennvvn'),
  ('gdt3-nl',     'eennnnevvn'),
  ('gdt3-kt',     'eevvnnevvn'),
  ('gdt3-gia',    'eennnnnvvn'),
  ('gdt3-hq',     'eennnnnvvn'),
  ('gdt4',        'eennnnneen'),
  ('gdt5-hd',     'eenvvvvvvn'),
  ('gdt5-sx',     'eevevvvvvn'),
  ('gdt5-gh',     'eevvevvvvn'),
  ('gdt5-nt',     'eevvvnevvn'),
  ('gdt5-dg',     'eevvvnvvvn'),
  ('pr',          'eennnenvvn'),
  ('pr-price',    'evnnnvnvvn'),
  ('p-tasks',     'vvvvvvvvvv'),
  ('p-bids',      'eevvvvvvvn'),
  ('p-approvals', 'nennnnneen'),
  ('p-pr',        'eennnenvvn'),
  ('p-library',   'eeevvvevvn'),
  ('p-admin',     'nnnnnnnnne')
) as m(code, s)
cross join app_role r;

-- NV chi thay Hieu qua kinh doanh o goi minh phu trach (CR-001 R15)
update role_permission set own_only = true
 where resource_code = 'gdt3-hq' and role_id = (select id from app_role where code = 'nv');

-- ---------- Bao cao chuan ----------
insert into report_def(code, name, description, has_sensitive, sort) values
 ('OVERVIEW',          'Tổng quan lãnh đạo',          'Số gói theo giai đoạn, cờ hạn, giá trị pipeline, gói sắp nộp', true, 1),
 ('BID_GRID',          'Chi tiết gói thầu (lưới)',     'Lọc, chọn cột; cột giá và hiệu quả theo quyền', true, 2),
 ('WIN_RATE',          'Tỷ lệ trúng thầu',             'Theo tháng, chủ đầu tư, hình thức', true, 3),
 ('STAGE_TIME',        'Thời gian xử lý theo giai đoạn','Trung bình số ngày mỗi giai đoạn so với hạn chuẩn', false, 4),
 ('APPROVAL_TIME',     'Thời gian phê duyệt',          'Theo cấp duyệt, số hồ sơ đang chờ', false, 5),
 ('WORKLOAD',          'Khối lượng việc theo người',   'Việc đang mở, trễ hạn, bị chặn theo người và đơn vị', false, 6),
 ('PRODUCTION_LOAD',   'Tải sản xuất',                 'Số lượng lồng của các gói trúng theo tháng cần hàng', false, 7),
 ('PR_STATUS',         'Tình trạng Mua hàng PR',       'PR theo trạng thái, PR lỗi đồng bộ Oracle', true, 8),
 ('CAPABILITY_EXPIRY', 'Hồ sơ năng lực sắp hết hạn',   'Chứng chỉ, giấy tờ sắp hoặc đã hết hạn', false, 9);

-- Thu tu nv tb rd nm vt mh qc gd ct it ; x = Xuat, v = Xem, n = Khong
insert into role_report(role_id, report_code, level)
select r.id, m.code,
       case substr(m.s, r.sort, 1) when 'x' then 'EXPORT' when 'v' then 'VIEW' else 'NONE' end
from (values
  ('OVERVIEW',          'vxnnnnnxxn'),
  ('BID_GRID',          'vxnnnnnxxn'),
  ('WIN_RATE',          'vxnnnnnxxn'),
  ('STAGE_TIME',        'nxnnnnnxxn'),
  ('APPROVAL_TIME',     'nxnnnnnxxn'),
  ('WORKLOAD',          'nxnvnnnxxn'),
  ('PRODUCTION_LOAD',   'nxnxvnnxxn'),
  ('PR_STATUS',         'nxnnnxnxxn'),
  ('CAPABILITY_EXPIRY', 'nxnnnnxvvn')
) as m(code, s)
cross join app_role r;

-- ---------- Danh muc ----------
insert into catalog_item(type, code, name, sort, hidden) values
 ('METHOD', 'CHCT', 'Chào hàng cạnh tranh', 1, false),
 ('METHOD', 'DTRR', 'Đấu thầu rộng rãi trong nước', 2, false),
 ('METHOD', 'DTQT', 'Đấu thầu quốc tế', 3, false),
 ('METHOD', 'EGP',  'E-GP', 4, false),
 ('METHOD', 'CDT',  'Chỉ định thầu', 5, true),
 ('INVESTOR', 'CDT-A', 'Ban QLDA Thủy sản Mẫu A', 1, false),
 ('INVESTOR', 'CDT-B', 'Sở NN&PTNT Mẫu B', 2, false),
 ('INVESTOR', 'CDT-C', 'Tập đoàn nuôi biển Mẫu C', 3, false),
 ('INVESTOR', 'CDT-D', 'Ban QLDA Thủy sản Mẫu D', 4, false),
 ('INVESTOR', 'CDT-E', 'Sở NN&PTNT Mẫu E', 5, false),
 ('INVESTOR', 'CDT-F', 'Công ty Nuôi trồng Mẫu F', 6, false),
 ('INVESTOR', 'CDT-G', 'HTX Thủy sản Mẫu G', 7, false),
 ('INVESTOR', 'CDT-H', 'Tập đoàn nuôi biển Mẫu H', 8, false),
 ('REGION', 'VN-A', 'Vùng nuôi Mẫu A', 1, false),
 ('REGION', 'VN-B', 'Vùng nuôi Mẫu B', 2, false),
 ('REGION', 'VN-C', 'Vùng nuôi Mẫu C', 3, false),
 ('REGION', 'VN-D', 'Vùng nuôi Mẫu D', 4, false),
 ('REGION', 'VN-E', 'Vùng nuôi Mẫu E', 5, false),
 ('REGION', 'VN-F', 'Vùng nuôi Mẫu F', 6, false),
 ('REGION', 'VN-G', 'Vùng nuôi Mẫu G', 7, false),
 ('REGION', 'VN-H', 'Vùng nuôi Mẫu H', 8, false),
 ('PRODUCT', 'L44', 'Lồng nuôi 4x4', 1, false),
 ('PRODUCT', 'L88', 'Lồng nuôi 8x8', 2, false),
 ('PRODUCT', 'LDN', 'Đoạn lối đi nổi', 3, false),
 ('PRODUCT', 'MSK', 'Module sân khấu phao', 4, false),
 ('COST', 'A', 'Nguyên vật liệu (HDPE, inox, neo)', 1, false),
 ('COST', 'B', 'Nhân công sản xuất', 2, false),
 ('COST', 'C', 'Chi phí sản xuất chung, khấu hao', 3, false),
 ('COST', 'D', 'Vận chuyển', 4, false),
 ('COST', 'E', 'Lắp đặt, hạ thủy', 5, false),
 ('COST', 'F', 'Bảo hành', 6, false),
 ('COST', 'G', 'Chi phí dự thầu, bảo lãnh, tài chính', 7, false),
 ('COST', 'H', 'Dự phòng rủi ro', 8, false),
 ('REASON', 'KT',  'Điểm kỹ thuật thấp hơn ngưỡng tối thiểu', 1, false),
 ('REASON', 'GIA', 'Giá dự thầu cao hơn nhà thầu xếp hạng 1', 2, false),
 ('REASON', 'NL',  'Hợp đồng tương tự chưa đáp ứng yêu cầu năng lực', 3, false),
 ('REASON', 'HUY', 'Chủ đầu tư hủy thầu', 4, false),
 ('REASON', 'KTG', 'Không tham gia (quyết định nội bộ)', 5, false),
 ('CAP_CATEGORY', 'PHAP_LY',  'Pháp lý doanh nghiệp', 1, false),
 ('CAP_CATEGORY', 'CHUNG_CHI','Chứng chỉ chất lượng', 2, false),
 ('CAP_CATEGORY', 'HD_TT',    'Hợp đồng tương tự', 3, false),
 ('CAP_CATEGORY', 'TAI_CHINH','Báo cáo tài chính', 4, false),
 ('CAP_CATEGORY', 'NHAN_SU',  'Nhân sự chủ chốt', 5, false);

-- ---------- Cau hinh ----------
insert into app_setting(key, value) values
 ('sla',      '{"gdt1":3,"gdt2":5,"gdt3":7,"gdt4":3,"gdt5":14,"soonDays":3}'),
 ('hq',       '{"min":12,"buf":2}'),
 ('security', '{"maxFail":5,"lockMin":15}'),
 ('screening','{"pass":70,"drop":40,"items":[{"id":"k1","text":"Hợp đồng tương tự đáp ứng yêu cầu năng lực","must":true,"w":25},{"id":"k2","text":"Sản phẩm nằm trong danh mục kỹ thuật hiện có","must":true,"w":20},{"id":"k3","text":"Tiến độ giao hàng khả thi với công suất nhà máy","must":false,"w":20},{"id":"k4","text":"Biên lợi nhuận ước tính đạt mức tối thiểu","must":false,"w":15},{"id":"k5","text":"Chủ đầu tư có lịch sử thanh toán tốt","must":false,"w":10},{"id":"k6","text":"Quy định về chứng chỉ chất lượng đáp ứng được","must":true,"w":10}]}');

-- Chuoi duyet theo gia tri (ty dong); cap 2 = Truong BDT, cap 3 = Giam doc, cap 4 = Chu tich
insert into approval_rule(label, min_value, max_value, method_code, need_l2, need_l3, need_l4, sort) values
 ('Đấu thầu quốc tế (mọi giá trị)', 0, null, 'DTQT', true, true, true, 1),
 ('Dưới 1 tỷ',              0,          1000000000, null, true, false, false, 2),
 ('Từ 1 đến dưới 3 tỷ',     1000000000, 3000000000, null, true, true,  false, 3),
 ('Từ 3 tỷ trở lên',        3000000000, null,       null, true, true,  true,  4);

-- ---------- Mau ke hoach (CR-002, viec la) ----------
-- stage: giai doan tinh han (0..4), 9 = Mua hang PR ; offset_days: so ngay truoc ngay ket thuc giai doan
insert into plan_template(code, parent_code, name, stage, offset_days, area, role_code, required, depends_on, sort) values
 ('T0.1',  null,   'Xác nhận phân công và kế hoạch', 0, 0, 'ke-hoach', 'tb', true, '', 1),
 ('T1.1',  null,   'Tải HSMT và tài liệu kèm theo', 1, 2, 'gdt1', 'nv', true, '', 2),
 ('T1.2',  null,   'Đánh giá QCĐP theo vùng nuôi', 1, 1, 'gdt1', 'nv', false, 'T1.1', 3),
 ('T1.3',  null,   'Kiểm tra hạt nhựa HDPE PE100 (MFI 0,05–0,1)', 1, 1, 'gdt1', 'nv', false, 'T1.1', 4),
 ('T1.4',  null,   'Ghi điều khoản pháp lý, thông tin chung', 1, 1, 'gdt1', 'nv', false, 'T1.1', 5),
 ('T1.5',  null,   'Quyết định tham gia', 1, 0, 'gdt1', 'tb', true, 'T1.2,T1.3,T1.4', 6),
 ('T2.1a', 'T2.1', 'Gửi yêu cầu bóc tách', 2, 5, 'gdt2-rnd', 'nv', false, 'T1.5', 7),
 ('T2.1b', 'T2.1', 'Khảo sát khu vực lắp ráp', 2, 4, 'gdt2-rnd', 'rd', false, 'T2.1a', 8),
 ('T2.1c', 'T2.1', 'Ghi bản vẽ và BOM', 2, 3, 'gdt2-rnd', 'rd', false, 'T2.1a', 9),
 ('T2.1d', 'T2.1', 'Chốt bản vẽ và BOM', 2, 3, 'gdt2-rnd', 'nv', true, 'T2.1c', 10),
 ('T2.2a', 'T2.2', 'Gửi yêu cầu công suất', 2, 3, 'gdt2-nm', 'nv', false, 'T2.1d', 11),
 ('T2.2b', 'T2.2', 'Ghi công suất, số ca, số ngày', 2, 2, 'gdt2-nm', 'nm', false, 'T2.2a', 12),
 ('T2.2c', 'T2.2', 'Chốt thời gian sản xuất', 2, 2, 'gdt2-nm', 'nv', true, 'T2.2b', 13),
 ('T2.3a', 'T2.3', 'Gửi yêu cầu vận chuyển', 2, 2, 'gdt2-vt', 'nv', false, 'T2.2c', 14),
 ('T2.3b', 'T2.3', 'Ghi phương án (xe, chuyến, tuyến)', 2, 1, 'gdt2-vt', 'vt', false, 'T2.3a', 15),
 ('T2.3c', 'T2.3', 'Chốt phương án vận chuyển', 2, 1, 'gdt2-vt', 'nv', true, 'T2.3b', 16),
 ('T2.4',  null,   'Chuyển sang GĐT3', 2, 0, 'gdt2-rnd', 'nv', true, 'T2.1d,T2.2c,T2.3c', 17),
 ('T3.1a', 'T3.1', 'Giấy đăng ký doanh nghiệp', 3, 4, 'gdt3-nl', 'nv', false, 'T2.4', 18),
 ('T3.1b', 'T3.1', 'Hồ sơ năng lực công ty', 3, 4, 'gdt3-nl', 'nv', false, 'T2.4', 19),
 ('T3.1c', 'T3.1', 'Hợp đồng tương tự đã thực hiện', 3, 4, 'gdt3-nl', 'nv', false, 'T2.4', 20),
 ('T3.1d', 'T3.1', 'Báo cáo tài chính 3 năm gần nhất', 3, 4, 'gdt3-nl', 'nv', false, 'T2.4', 21),
 ('T3.2a', 'T3.2', 'Đề xuất kỹ thuật', 3, 4, 'gdt3-kt', 'nv', false, 'T2.4', 22),
 ('T3.2b', 'T3.2', 'Biện pháp thi công, lắp ráp', 3, 4, 'gdt3-kt', 'nv', false, 'T2.4', 23),
 ('T3.2c', 'T3.2', 'Chứng chỉ vật liệu HDPE (MFI)', 3, 4, 'gdt3-kt', 'qc', false, 'T2.4', 24),
 ('T3.3a', 'T3.3', 'Lập và chốt bảng giá dự thầu', 3, 3, 'gdt3-gia', 'nv', true, 'T2.4', 25),
 ('T3.3b', 'T3.3', 'Bảo đảm dự thầu', 3, 3, 'gdt3-gia', 'nv', false, 'T2.4', 26),
 ('T3.4',  null,   'Lập hiệu quả kinh doanh', 3, 2, 'gdt3-hq', 'nv', false, 'T3.3a', 27),
 ('T3.5',  null,   'Xác nhận hiệu quả kinh doanh', 3, 1, 'gdt3-hq', 'tb', true, 'T3.4', 28),
 ('T3.6',  null,   'Rà đủ thành phần và trình duyệt (cấp 1)', 3, 0, 'gdt3-nl', 'nv', true, 'T3.5', 29),
 ('T4.1',  null,   'Duyệt cấp 2', 4, 2, 'gdt4', 'tb', false, 'T3.6', 30),
 ('T4.2',  null,   'Duyệt cấp 3', 4, 1, 'gdt4', 'gd', false, 'T4.1', 31),
 ('T4.3',  null,   'Duyệt cấp 4', 4, 1, 'gdt4', 'ct', false, 'T4.2', 32),
 ('T4.4',  null,   'Đóng gói, kiểm tra và nộp thầu', 4, 0, 'gdt4', 'nv', true, 'T4.1,T4.2,T4.3', 33),
 ('T4.5',  null,   'Ghi kết quả thầu', 4, null, 'gdt4', 'nv', true, 'T4.4', 34),
 ('P.1',   null,   'Lập PR từ BOM đã chốt', 9, null, 'pr', 'mh', false, 'T2.1d', 35),
 ('P.2',   null,   'Xuất tệp PR, gửi Oracle', 9, null, 'pr', 'mh', false, 'P.1', 36);
