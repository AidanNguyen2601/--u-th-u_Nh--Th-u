-- Bao cao chuan bo sung (dashboard dung API rieng /api/dashboard, khong can khai bao o day)
insert into report_def(code, name, description, has_sensitive, sort) values
 ('MONTHLY_ACTIVITY',  'Hoạt động dự thầu theo tháng',      'Gói mới, đã nộp, trúng / không trúng, giá trị trúng theo từng tháng trong năm', true, 10),
 ('INVESTOR_SUMMARY',  'Tổng hợp theo chủ đầu tư',          'Số gói, kết quả, tỷ lệ trúng, giá trị theo từng chủ đầu tư', true, 11),
 ('REGION_PRODUCT',    'Tổng hợp theo vùng nuôi và cấu hình','Số gói, số lượng lồng, kết quả theo vùng nuôi và cấu hình sản phẩm', true, 12),
 ('DEADLINE_SCHEDULE', 'Lịch hạn nộp thầu',                 'Gói sắp đến hạn nộp theo tuần, gói quá hạn nộp chưa có kết quả', false, 13);

-- Thu tu vai: nv tb rd nm vt mh qc gd ct it ; x = Xuat, v = Xem, n = Khong
insert into role_report(role_id, report_code, level)
select r.id, m.code,
       case substr(m.s, r.sort, 1) when 'x' then 'EXPORT' when 'v' then 'VIEW' else 'NONE' end
from (values
  ('MONTHLY_ACTIVITY',  'vxnnnnnxxn'),
  ('INVESTOR_SUMMARY',  'vxnnnnnxxn'),
  ('REGION_PRODUCT',    'vxnvnnnxxn'),
  ('DEADLINE_SCHEDULE', 'vxvvvvvxxn')
) as m(code, s)
cross join app_role r;
