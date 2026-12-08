# Siam Brothers · Hệ thống dự thầu cho nhà thầu

Hệ thống quản lý đấu thầu phía **nhà thầu** (Siam Brothers dự thầu cung cấp phao HDPE, lồng nuôi), dựng theo prototype `SIAM-prototype-review 1.html` (UX v1, đã gồm CR-001 và CR-002).

- **Backend**: Java 21, Spring Boot 3.4, PostgreSQL 17, Flyway, JWT + xác thực hai lớp (TOTP) — thư mục `backend/`
- **App di động**: Flutter (Android, iOS, chạy được cả bản web) — thư mục `mobile/`
- **Báo cáo**: 9 báo cáo chuẩn, xuất **Excel (.xlsx), PDF, CSV**

> Dữ liệu mẫu (27 gói, 17 tài khoản) là **dữ liệu giả** để demo. Tắt bằng `SEED_DEMO=false` khi triển khai thật.

---

## 1. Chạy nhanh (chỉ cần Docker Desktop)

```powershell
docker compose -p siam up -d --build
```

- API: http://localhost:8080/api · Tài liệu API (Swagger): http://localhost:8080/swagger-ui.html
- Lần đầu mất vài phút để tải thư viện. Dữ liệu mẫu tự tạo khi CSDL còn trống.

Chạy kèm **bản web của app** (để xem app trên máy tính, không cần điện thoại):

```powershell
docker compose -p siam --profile web up -d
```

Mở http://localhost:8090 (cần build bản web trước, xem mục 4).

Kiểm thử tự động API theo từng vai (45+ kiểm tra phân quyền, vùng dữ liệu, luồng duyệt, báo cáo):

```powershell
docker run --rm --network siam_default -e BASE=http://api:8080/api -v "${PWD}/scripts:/s" alpine:3.20 sh -c "apk add -q bash curl jq coreutils && bash /s/smoke-test.sh"
```

## 2. Tài khoản demo

Mật khẩu chung: `Siam@2026` (đổi bằng biến `SEED_PASSWORD`). Vai có MFA nhập mã demo `123456` (đổi bằng `MFA_DEMO_CODE`, để trống khi triển khai thật để bắt buộc dùng ứng dụng xác thực).

| Tài khoản | Người · Vai | Ghi chú |
|---|---|---|
| `nva` | Nguyễn Văn An · NV Ban đấu thầu | |
| `ltngoc` | Lý Thị Ngọc · NV Ban đấu thầu | |
| `bdhai` | Bùi Đức Hải · NV Ban đấu thầu | **Vùng dữ liệu riêng: chỉ gói mình phụ trách/tham gia** |
| `ttb` | Trần Thị Bình · Trưởng Ban đấu thầu | MFA |
| `lvc` | Lê Văn Cường · R&D | Không thấy khu Giá, Hiệu quả |
| `pvd` | Phạm Văn Dũng · Nhà máy | |
| `dtha` | Đặng Thu Hà · Nhà máy | **Chỉ thấy gói ở vùng nuôi A, B, C** |
| `hve` | Hoàng Văn Em · Vận tải | |
| `ptlan` | Phan Thị Lan · Mua hàng | |
| `vtson` | Vũ Thanh Sơn · QA/QC | |
| `giamdoc` | Đỗ Hải Nam · Giám đốc | MFA, duyệt cấp 3 |
| `chutich` | Ngô Quang Phong · Chủ tịch | MFA, duyệt cấp 4 |
| `tcminh` | Trịnh Công Minh · Quản trị IT | MFA, quản trị duy nhất, không xem nội dung gói |
| `ntoanh` | Nguyễn Thị Oanh | Tài khoản đang bị khóa (demo mở khóa) |

## 3. Chức năng

| Mục (theo prototype) | Có gì |
|---|---|
| P01 Đăng nhập | Mật khẩu + MFA (TOTP), khóa tạm sau 5 lần sai, buộc đổi mật khẩu tạm |
| P02 Việc của tôi | "Đang đến lượt tôi" (theo người giữ việc của từng gói) và "Kế hoạch của tôi" (việc được giao, trễ / sắp hạn / bị chặn) |
| P03 Gói thầu | Danh sách có chip giai đoạn GĐT × trạng thái con × người giữ × cờ hạn; Pipeline GĐT1–5 + Kết thúc; tìm nhanh |
| P04 Tạo gói 3 bước | Thông tin → Phân công và kế hoạch (việc sinh sẵn theo hạn chuẩn, tính lùi từ hạn nộp) → Xác nhận; NV tạo thì Trưởng ban xác nhận |
| P05 Hồ sơ gói | Một trang cuộn: Tổng quan, Kế hoạch, GĐT1 đánh giá sơ bộ + quyết định tham gia, GĐT2 3 thẻ R&D / Nhà máy / Vận tải, GĐT3 Năng lực, Kỹ thuật, **Giá**, **Hiệu quả kinh doanh** (8 nhóm chi phí A–H, biên, giá sàn, ngưỡng 12%), GĐT4 chuỗi duyệt, nộp, kết quả, phân tích gói trượt, GĐT5 Sau thầu 8 bước, tệp, trao đổi, nhật ký. Nút thao tác do máy chủ tính theo trạng thái + quyền |
| P06 Phê duyệt | Duyệt 4 cấp theo ngưỡng giá trị (dưới 1 tỷ: cấp 2; 1–3 tỷ: cấp 2–3; từ 3 tỷ và đấu thầu quốc tế: cấp 2–4); trả lại bắt buộc có ý kiến |
| P07 Mua hàng PR | Lập PR từ BOM đã chốt, xuất tệp nhập Oracle Fusion (CSV, tên cột giả định – K8), cập nhật trạng thái Oracle |
| P08 Thư viện | Hồ sơ năng lực, chứng chỉ; cảnh báo sắp/đã hết hạn |
| P09 Báo cáo | 9 báo cáo, xem trên app, xuất Excel/PDF/CSV |
| P10–P13 Quản trị | Người dùng, vai + vùng dữ liệu, ma trận quyền chức năng, quyền báo cáo, danh mục, chuỗi duyệt, hạn chuẩn, mẫu kế hoạch, nhật ký |
| P14 Tài khoản | Thông tin, quyền của tôi, đổi mật khẩu, bật/tắt MFA |

### Phân quyền 3 lớp

1. **Theo chức năng** — ma trận *vai × khu/trang* với mức Không / Xem / Sửa (lấy đúng ma trận 10 vai của prototype). Khu Giá và Hiệu quả kinh doanh bị **khóa cứng** với R&D, Nhà máy, Vận tải, QA/QC, Mua hàng, Quản trị IT. Có cờ **"chỉ gói mình"** (ví dụ NV chỉ thấy Hiệu quả kinh doanh ở gói mình phụ trách). Vai không có quyền chỉ thấy dòng trung tính "Giới hạn theo quyền", không lộ tên mục.
2. **Theo vùng dữ liệu** — mỗi vai (hoặc riêng từng người) có phạm vi *Tất cả / Theo phòng ban / Chỉ gói mình phụ trách hoặc tham gia / Không*, và lọc thêm theo **vùng nuôi, chủ đầu tư, hình thức**. Áp dụng cho danh sách, hồ sơ, Việc của tôi, Phê duyệt, PR và mọi báo cáo.
3. **Theo báo cáo** — ma trận *vai × báo cáo* với mức Không / Xem / Xuất. Cột tiền trong báo cáo tự ẩn nếu vai không có quyền khu Giá; cột không có quyền không hiện trong danh sách chọn cột.

Mọi thay đổi quyền, xem/tải/xuất hồ sơ giá, xuất báo cáo, đăng nhập đều ghi **nhật ký**.

### 9 báo cáo chuẩn

| Mã | Báo cáo | Mặc định ai xem / xuất |
|---|---|---|
| OVERVIEW | Tổng quan lãnh đạo | NV xem; Trưởng ban, GĐ, CT xuất |
| BID_GRID | Chi tiết gói thầu (lưới, chọn cột) | NV xem; Trưởng ban, GĐ, CT xuất |
| WIN_RATE | Tỷ lệ trúng thầu (tháng, chủ đầu tư, hình thức, lý do trượt) | NV xem; lãnh đạo xuất |
| STAGE_TIME | Thời gian xử lý theo giai đoạn so với hạn chuẩn | lãnh đạo |
| APPROVAL_TIME | Thời gian phê duyệt theo cấp | lãnh đạo |
| WORKLOAD | Khối lượng việc theo người, đơn vị | lãnh đạo; Nhà máy xem |
| PRODUCTION_LOAD | Tải sản xuất của gói trúng | Nhà máy, lãnh đạo; Vận tải xem |
| PR_STATUS | Tình trạng Mua hàng PR | Mua hàng, lãnh đạo |
| CAPABILITY_EXPIRY | Hồ sơ năng lực sắp hết hạn | QA/QC, Trưởng ban; GĐ, CT xem |

Quản trị IT đổi được toàn bộ bảng này trong app (Quản trị → Quyền báo cáo).

## 4. App Flutter

Cùng một mã nguồn cho ra hai bản:
- **Bản web**: đầy đủ chức năng theo vai. Menu mở rộng hoặc thu gọn được (nút ☰ trên thanh tiêu đề). Mục **Giao diện** cho mỗi người tự chọn vị trí menu (trái / phải / trên / dưới), nền menu (tối / sáng), tông màu (6 bộ) và cỡ chữ. Cấu hình được lưu trên trình duyệt đó. Logo nằm ở `mobile/assets/logo.png`.
- **App điện thoại (Android/iOS)**: chỉ dùng để phê duyệt. Có màn Phê duyệt (Chờ tôi duyệt / Đã xử lý), thông báo và tài khoản. Hồ sơ gói thầu chỉ xem, chỉ có nút Duyệt / Trả lại. Muốn xem thử giao diện này trên web thì thêm `--dart-define=APPROVAL_ONLY=true` khi build.

**Song ngữ Việt / Anh**: bấm lá cờ trên thanh tiêu đề hoặc ở màn đăng nhập. Câu chữ trong app viết bằng tiếng Việt kèm `.tr` (hoặc `trf('… {0} …', [giá trị])` khi có tham số). Bản dịch tiếng Anh nằm ở `mobile/lib/core/i18n_en.dart`. Thêm câu mới thì thêm một dòng vào file đó; câu nào chưa có bản dịch sẽ hiện tiếng Việt. Dữ liệu do máy chủ trả về (tên gói, trạng thái, nội dung báo cáo) hiện vẫn là tiếng Việt.

**Dashboard** (mục Tổng quan, `/api/dashboard`): chỉ số chính, gói theo giai đoạn, kết quả 12 tháng, chủ đầu tư, hạn nộp sắp tới, kết quả gần đây. Số liệu theo vùng dữ liệu của người xem; số tiền chỉ hiện với vai có quyền khu Giá.

**Báo cáo chuẩn** (13 báo cáo, xuất Excel / PDF / CSV theo quyền): ngoài 9 báo cáo ban đầu, migration `V3__standard_reports.sql` thêm Hoạt động dự thầu theo tháng, Tổng hợp theo chủ đầu tư, Tổng hợp theo vùng nuôi và cấu hình, Lịch hạn nộp thầu. Bộ lọc báo cáo có thêm khoảng ngày theo hạn nộp.

**Dữ liệu demo**: khi CSDL trống, máy chủ tự tạo 27 gói mẫu GT-năm-001…027 (mỗi gói đứng đúng một bước của quy trình) và khoảng 100 gói sinh thêm trải 18 tháng (mã từ 101 và năm trước). Tổng khoảng 130 gói, kèm 31 PR, 25 hồ sơ năng lực, trao đổi, thông báo. Việc sinh mất khoảng 1 phút sau khi máy chủ khởi động. Tắt phần sinh thêm bằng `SEED_DEMO_BULK=false`. Làm mới toàn bộ dữ liệu demo (**xoá dữ liệu hiện có**):

```powershell
docker compose -p siam rm -sf api db
docker volume rm siam_dbdata
docker compose -p siam up -d db api
```

**Kịch bản nghiệp vụ** (menu *Kịch bản nghiệp vụ*): 12 luồng, mỗi bước ghi tài khoản nên đăng nhập và các gói / PR đang đứng đúng bước đó, lấy trực tiếp từ dữ liệu qua `GET /api/guide/samples`.

**Sổ tay hướng dẫn** (menu *Sổ tay hướng dẫn*): 14 chương, ảnh chụp màn hình thật, nút mở thẳng chức năng. Nội dung ở `mobile/assets/manual/manual.json`, ảnh ở `mobile/assets/manual/img/`. Bản in / PDF là trang `manual.html` (đọc cùng tệp JSON).

**Mở thẳng một màn hình qua địa chỉ web**: `?page=bids` (dashboard, tasks, bids, approvals, pr, library, reports, admin, scenarios, manual) · `?bid=GT-2026-014&zone=gdt1` · `?report=WIN_RATE` · `?open=create` hoặc `?open=appearance`.

Máy chưa cần cài Flutter: build bằng Docker.

```powershell
docker run --rm -v "${PWD}/mobile:/app" -w /app ghcr.io/cirruslabs/flutter:stable flutter build web --release --dart-define=API_BASE=http://localhost:8080
```

```powershell
docker run --rm -v "${PWD}/mobile:/app" -w /app ghcr.io/cirruslabs/flutter:stable flutter build apk --release --dart-define=API_BASE=http://192.168.1.10:8080
```

- Tệp APK nằm ở `mobile/build/app/outputs/flutter-apk/app-release.apk`. Thay `192.168.1.10` bằng địa chỉ máy chạy backend trong mạng nội bộ; người dùng cũng đổi được địa chỉ máy chủ ngay ở màn đăng nhập.
- Bản iOS cần máy Mac có Xcode (`flutter build ipa`).

**Chạy trên máy giả lập Android có sẵn (Flutter ở `C:\dev\flutter`)**: bật máy giả lập, rồi chạy

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-android.ps1
```

Gradle không build được trong thư mục có dấu ("Đấu thầu"), nên script chép mã sang `%USERPROFILE%\siam-build\mobile` rồi build và cài. App trên máy giả lập gọi backend qua `http://10.0.2.2:8080` (chính là máy tính của bạn).

## 5. Cấu trúc mã

```
backend/src/main/java/vn/siam/bidding/
  auth/        đăng nhập, MFA, /auth/me (quyền đã tính sẵn cho app)
  security/    JWT, AccessService (phân quyền 3 lớp), TOTP
  iam/         người dùng, phòng ban, vai, ma trận quyền, vùng dữ liệu, quyền báo cáo, quản trị
  bid/         gói thầu, BidWorkflow (luồng GĐT1–5), BidView (chip giai đoạn, cờ hạn), HqCalc (hiệu quả kinh doanh)
  task/        kế hoạch và phân công, Việc của tôi, Phê duyệt, thông báo
  pr/ library/ Mua hàng PR, Thư viện
  report/      9 báo cáo + xuất Excel / PDF / CSV
  seed/        tài khoản và dữ liệu mẫu
backend/src/main/resources/db/migration/   lược đồ CSDL + dữ liệu tham chiếu (ma trận quyền, danh mục, ngưỡng duyệt)
mobile/lib/    app Flutter (core, widgets, screens, screens/admin)
scripts/smoke-test.sh   kiểm thử API theo vai
```

## 6. Giả định đang chờ khách xác nhận (giữ như prototype)

K1–K12 và CR-001 của prototype: ngưỡng duyệt theo giá trị, ngưỡng biên 12%, 8 nhóm chi phí A–H, tên cột mẫu nhập Oracle (K8), GĐT2 làm tuần tự hay song song (hệ thống cho phép gửi 3 thẻ song song), ai quyết định tham gia (Trưởng ban). Tất cả chỉnh được trong Quản trị, không cần sửa mã.

## 7. Trước khi triển khai thật

- Đặt `JWT_SECRET`, `DB_PASSWORD` mạnh; `SEED_DEMO=false`; để trống `MFA_DEMO_CODE`.
- Chạy sau HTTPS (reverse proxy). Tệp tải xuống trên app dùng liên kết có mã truy cập trong URL; khi lên HTTPS nên đổi sang mã tải một lần.
- Sao lưu volume `dbdata` (CSDL) và `files` (tệp đính kèm).
