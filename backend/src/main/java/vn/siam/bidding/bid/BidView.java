package vn.siam.bidding.bid;

import org.springframework.stereotype.Service;
import vn.siam.bidding.catalog.RefData;
import vn.siam.bidding.common.Maps;

import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.*;

/**
 * Mo hinh hien thi 1 goi (giong C-STAGECHIP cua prototype):
 * giai doan x trang thai con x nguoi dang giu viec x co han (Dung han / Sap han / Qua han).
 */
@Service
public class BidView {
    public static final String[] STAGE_NAMES = {"", "Tiếp nhận HSMT", "Bóc tách kỹ thuật", "Lập HSDT", "Duyệt và nộp", "Sau thầu"};
    public static final List<String> UNITS = List.of("rd", "nm", "vt");
    public static final Map<String, String> UNIT_NAME = Map.of("rd", "R&D", "nm", "Nhà máy", "vt", "Vận tải");
    public static final Map<String, String> UNIT_AREA = Map.of("rd", "gdt2-rnd", "nm", "gdt2-nm", "vt", "gdt2-vt");
    private static final Map<String, String> UNIT_WHAT = Map.of("rd", "bản vẽ và BOM", "nm", "công suất", "vt", "phương án vận chuyển");
    private static final Map<String, String> UNIT_ASK = Map.of("rd", "bóc tách", "nm", "công suất", "vt", "vận chuyển");

    /** label, tone, holderRole, todo, zone */
    record Sub(String label, String tone, String holder, String todo, String zone) {}

    static final Map<String, Sub> SUB = new LinkedHashMap<>();
    static {
        SUB.put("g1-moi", new Sub("Mới tạo, chờ HSMT", "info", "nv", "Tải HSMT lên", "gdt1"));
        SUB.put("g1-sobo", new Sub("Đang đánh giá sơ bộ", "info", "nv", "Hoàn tất phiếu đánh giá sơ bộ", "gdt1"));
        SUB.put("g1-quyet", new Sub("Chờ quyết định tham gia", "warning", "tb", "Quyết định tham gia", "gdt1"));
        SUB.put("g3-lap", new Sub("Đang lập HSDT", "info", "nv", "Hoàn thiện hồ sơ dự thầu", "gdt3-nl"));
        SUB.put("g3-hq", new Sub("Đủ thành phần, chờ xác nhận hiệu quả", "warning", "tb", "Xác nhận hiệu quả kinh doanh", "gdt3-hq"));
        SUB.put("g3-du", new Sub("Đủ thành phần, chờ trình", "info", "nv", "Trình duyệt HSDT", "gdt3-nl"));
        SUB.put("g4-c2", new Sub("Chờ duyệt cấp 2", "warning", "tb", "Duyệt HSDT cấp 2", "gdt4"));
        SUB.put("g4-c3", new Sub("Chờ duyệt cấp 3", "warning", "gd", "Duyệt HSDT cấp 3", "gdt4"));
        SUB.put("g4-c4", new Sub("Chờ duyệt cấp 4", "warning", "ct", "Duyệt HSDT cấp 4", "gdt4"));
        SUB.put("g4-tra", new Sub("Bị trả lại, chờ chỉnh sửa", "danger", "nv", "Chỉnh sửa HSDT bị trả lại", "gdt3-nl"));
        SUB.put("g4-nop", new Sub("Đã duyệt đủ, chờ nộp", "info", "nv", "Ghi nhận nộp thầu", "gdt4"));
        SUB.put("g4-danop", new Sub("Đã nộp, chờ kết quả", "info", "nv", "Ghi kết quả thầu", "gdt4"));
        SUB.put("truot-cho", new Sub("Không trúng, chờ phân tích", "warning", "nv", "Ghi phân tích sau thầu", "gdt4"));
        SUB.put("truot", new Sub("Không trúng, đã phân tích", "danger", null, "", "gdt4"));
        SUB.put("g5-tt", new Sub("Đang thương thảo hợp đồng", "info", "nv", "Ghi kết quả thương thảo", "gdt5-hd"));
        SUB.put("g5-ky", new Sub("Chờ ký hợp đồng, bảo đảm", "warning", "nv", "Ghi hợp đồng đã ký", "gdt5-hd"));
        SUB.put("g5-kh", new Sub("Lập kế hoạch sản xuất, giao hàng", "info", "nv", "Ghi kế hoạch sản xuất, giao hàng", "gdt5-sx"));
        SUB.put("g5-giao", new Sub("Đang sản xuất, giao hàng", "info", "vt", "Cập nhật tiến độ đợt giao", "gdt5-gh"));
        SUB.put("g5-nt", new Sub("Nghiệm thu, bàn giao", "info", "nv", "Ghi biên bản nghiệm thu", "gdt5-nt"));
        SUB.put("g5-dg", new Sub("Chờ đánh giá sau thầu", "warning", "tb", "Đánh giá sau thầu", "gdt5-dg"));
        SUB.put("g5-xong", new Sub("Hoàn tất", "success", null, "", "gdt5-dg"));
        SUB.put("dong", new Sub("Đã đóng, hủy", "", null, "", "tongquan"));
    }

    /** 8 buoc Sau thau: ma, ten, khu quyen, trang thai con sau khi xong */
    public record PostStep(String code, String name, String area, String nextSub) {}

    public static final List<PostStep> POST_STEPS = List.of(
            new PostStep("5.1", "Nhận kết quả, xác nhận trúng", "gdt5-hd", "g5-tt"),
            new PostStep("5.2", "Thương thảo hợp đồng", "gdt5-hd", "g5-ky"),
            new PostStep("5.3", "Ký hợp đồng, bảo đảm thực hiện", "gdt5-hd", "g5-kh"),
            new PostStep("5.4", "Bàn giao, yêu cầu kế hoạch", "gdt5-sx", "g5-kh"),
            new PostStep("5.5", "Kế hoạch sản xuất, giao hàng", "gdt5-sx", "g5-giao"),
            new PostStep("5.6", "Theo dõi sản xuất, đợt giao", "gdt5-gh", "g5-nt"),
            new PostStep("5.7", "Nghiệm thu, bàn giao", "gdt5-nt", "g5-dg"),
            new PostStep("5.8", "Đánh giá sau thầu", "gdt5-dg", "g5-xong"));

    private final RefData ref;

    public BidView(RefData ref) { this.ref = ref; }

    /** Ket qua mo hinh hien thi */
    public record View(String label, String tone, String holderRole, Long holderUserId, String holderName, String todo, String zone) {
        public Map<String, Object> toMap() {
            return Maps.of("label", label, "tone", tone, "holderRole", holderRole, "holderUserId", holderUserId,
                    "holderName", holderName, "todo", todo, "zone", zone);
        }
    }

    public View view(Bid b, List<BidUnitCard> cards, List<BidApproval> approvals, Map<Long, String> userNames) {
        String label, tone, holder, todo, zone;
        Long holderId = null;
        if (b.getStage() == 2 && "DANG".equals(b.getStatus())) {
            Map<String, BidUnitCard> cm = new HashMap<>();
            cards.forEach(c -> cm.put(c.getUnit(), c));
            String u = UNITS.stream().filter(k -> cm.get(k) == null || !"CHOT".equals(cm.get(k).getStatus())).findFirst().orElse(null);
            if (u == null) {
                label = "Đủ 3 bước, chờ chuyển GĐT3"; tone = "info"; holder = "nv"; todo = "Chuyển sang GĐT3"; zone = "gdt2-rnd";
            } else {
                BidUnitCard c = cm.get(u);
                String st = c == null ? "CHUA" : c.getStatus();
                zone = UNIT_AREA.get(u);
                switch (st) {
                    case "CHUA" -> { label = "Chờ gửi yêu cầu " + UNIT_ASK.get(u); tone = "info"; holder = "nv"; todo = "Gửi yêu cầu " + UNIT_ASK.get(u) + " cho " + UNIT_NAME.get(u); }
                    case "DANG" -> {
                        label = UNIT_NAME.get(u) + ("rd".equals(u) ? " đang bóc tách" : "nm".equals(u) ? " đang ghi công suất" : " đang lập phương án");
                        tone = "info"; holder = u; todo = "Ghi kết quả " + UNIT_WHAT.get(u); holderId = c.getAssigneeId();
                    }
                    default -> { label = "Chờ chốt " + UNIT_WHAT.get(u); tone = "warning"; holder = "nv"; todo = "Chốt " + UNIT_WHAT.get(u); }
                }
            }
        } else {
            Sub s = SUB.getOrDefault(b.getSubStatus(), SUB.get("dong"));
            label = s.label(); tone = s.tone(); holder = s.holder(); todo = s.todo(); zone = s.zone();
            if (b.getSubStatus().startsWith("g4-c")) {
                holderId = approvals.stream().filter(a -> "PENDING".equals(a.getStatus())).map(BidApproval::getApproverId)
                        .filter(Objects::nonNull).findFirst().orElse(null);
            }
            if ("g5-giao".equals(b.getSubStatus())) {
                holderId = cards.stream().filter(c -> "vt".equals(c.getUnit())).map(BidUnitCard::getAssigneeId).filter(Objects::nonNull).findFirst().orElse(null);
            }
        }
        if ("nv".equals(holder)) holderId = b.getOwnerId();
        String holderName = holderId != null ? userNames.get(holderId) : holder == null ? null : roleLabel(holder);
        return new View(label, tone, holder, holderId, holderName, todo, zone);
    }

    public static String roleLabel(String code) {
        return switch (code) {
            case "nv" -> "NV Ban đấu thầu";
            case "tb" -> "Trưởng Ban đấu thầu";
            case "rd" -> "R&D";
            case "nm" -> "Nhà máy";
            case "vt" -> "Vận tải";
            case "mh" -> "Mua hàng";
            case "qc" -> "QA/QC";
            case "gd" -> "Giám đốc";
            case "ct" -> "Chủ tịch";
            default -> code;
        };
    }

    /** Co han: Dung han / Sap han (<= soonDays) / Qua han */
    public Map<String, Object> flag(Bid b) {
        if (!b.isActive() || b.getStageDue() == null) return null;
        long n = ChronoUnit.DAYS.between(LocalDate.now(), b.getStageDue());
        int soon = ref.sla("soonDays", 3);
        if (n < 0) return Maps.of("key", "late", "days", n, "label", "Quá hạn " + (-n) + " ngày", "short", "Quá hạn", "tone", "danger");
        if (n <= soon) return Maps.of("key", "soon", "days", n, "label", n == 0 ? "Hạn hôm nay" : "Sắp hạn, còn " + n + " ngày", "short", "Sắp hạn", "tone", "warning");
        return Maps.of("key", "ok", "days", n, "label", "Đúng hạn, còn " + n + " ngày", "short", "Đúng hạn", "tone", "success");
    }

    public static String resultLabel(Bid b) {
        return switch (b.getStatus()) {
            case "DANG" -> "Đang xử lý";
            case "TRUNG" -> "g5-xong".equals(b.getSubStatus()) ? "Hoàn tất" : "Trúng";
            case "TRUOT" -> "Không trúng";
            default -> "Đã đóng";
        };
    }
}
