package vn.siam.bidding.seed;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import vn.siam.bidding.bid.*;
import vn.siam.bidding.bid.BidRepos.*;
import vn.siam.bidding.catalog.RefData;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.iam.Repos.UserRepo;
import vn.siam.bidding.library.CapabilityDoc;
import vn.siam.bidding.library.CapabilityDocRepo;
import vn.siam.bidding.notification.NotificationService;
import vn.siam.bidding.pr.PrLine;
import vn.siam.bidding.pr.PrRepos.PrLineRepo;
import vn.siam.bidding.pr.PrRepos.PrRepo;
import vn.siam.bidding.pr.PurchaseRequest;
import vn.siam.bidding.task.PlanService;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.*;

/**
 * Du lieu mau (DU LIEU GIA, chi de demo) - 27 goi mau rai deu GĐT1-5 nhu prototype + ~100 goi sinh them (seedBulk).
 * Chi chay khi app.seed.demo-data=true va chua co goi thau nao. Tat di khi trien khai that.
 */
@Component
@Order(2)
public class DemoDataSeeder implements ApplicationRunner {
    private static final Logger log = LoggerFactory.getLogger(DemoDataSeeder.class);
    private final boolean enabled;
    /** Sinh them ~100 goi de demo bao cao, dashboard (app.seed.demo-bulk, mac dinh bat) */
    private final boolean bulk;
    private final BidRepo bids;
    private final BidUnitCardRepo cards;
    private final BidPriceRepo prices;
    private final BidCostRepo costs;
    private final BidApprovalRepo approvals;
    private final BidPostStepRepo posts;
    private final BidTaskRepo tasks;
    private final BidStageLogRepo stageLogs;
    private final BidCommentRepo comments;
    private final BidActivityRepo activities;
    private final PrRepo prs;
    private final PrLineRepo prLines;
    private final CapabilityDocRepo docs;
    private final UserRepo users;
    private final PlanService plan;
    private final RefData ref;
    private final NotificationService notify;
    private final BidWorkflow wf;

    private final LocalDate today = LocalDate.now();
    private final OffsetDateTime now = OffsetDateTime.now();
    private Map<String, Long> uid;

    public DemoDataSeeder(@Value("${app.seed.demo-data:false}") boolean enabled, @Value("${app.seed.demo-bulk:true}") boolean bulk, BidRepo bids, BidUnitCardRepo cards, BidPriceRepo prices,
                          BidCostRepo costs, BidApprovalRepo approvals, BidPostStepRepo posts, BidTaskRepo tasks, BidStageLogRepo stageLogs,
                          BidCommentRepo comments, BidActivityRepo activities, PrRepo prs, PrLineRepo prLines, CapabilityDocRepo docs,
                          UserRepo users, PlanService plan, RefData ref, NotificationService notify, BidWorkflow wf) {
        this.enabled = enabled;
        this.bulk = bulk;
        this.bids = bids;
        this.cards = cards;
        this.prices = prices;
        this.costs = costs;
        this.approvals = approvals;
        this.posts = posts;
        this.tasks = tasks;
        this.stageLogs = stageLogs;
        this.comments = comments;
        this.activities = activities;
        this.prs = prs;
        this.prLines = prLines;
        this.docs = docs;
        this.users = users;
        this.plan = plan;
        this.ref = ref;
        this.notify = notify;
        this.wf = wf;
    }

    private static final String[] PRODUCT = {"", "L44", "L88", "LDN", "MSK"};
    private static final String[] PRODUCT_NAME = {"", "lồng nuôi 4x4", "lồng nuôi 8x8", "đoạn lối đi nổi", "module sân khấu phao"};
    private static final String[] INV = {"CDT-A", "CDT-B", "CDT-C", "CDT-D", "CDT-E", "CDT-F", "CDT-G", "CDT-H"};
    private static final String[] MET = {"CHCT", "DTRR", "DTQT", "EGP"};
    private static final String[] REG = {"VN-A", "VN-B", "VN-C", "VN-D", "VN-E", "VN-F", "VN-G", "VN-H"};
    private static final String[] OWNERS = {"nva", "ltngoc", "bdhai"};

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        if (!enabled || bids.count() > 0) return;
        uid = new HashMap<>();
        users.findAll().forEach(u -> uid.put(u.getUsername(), u.getId()));
        int year = today.getYear();

        // ---- Ket thuc / sau thau: (so, cau hinh, SL, CDT, hinh thuc, vung, gia tri trieu, han nop (ngay), nguoi PT)
        Bid b;
        b = mk(1, 2, 22, 1, 1, 1, 8100, -270, 1); won(b, "5.8", 0.85);
        b = mk(2, 1, 14, 0, 0, 0, 5200, -230, 0); won(b, "5.7", 0.86);
        b = mk(3, 4, 6, 3, 0, 3, 1800, -190, 2); won(b, "5.6", 0.84);
        b = mk(4, 2, 16, 4, 3, 4, 5400, -140, 0); won(b, "5.5", 0.87);
        b = mk(5, 1, 18, 6, 1, 6, 6200, -100, 0); won(b, "5.3", 0.85);
        b = mk(6, 2, 12, 2, 0, 2, 4100, -80, 1); won(b, "5.2", 0.86);
        b = mk(7, 3, 20, 4, 3, 4, 3300, -55, 2); won(b, "5.1", 0.85);
        b = mk(8, 2, 20, 1, 1, 1, 6800, -120, 0); lost(b, "KT", null, "Đối thủ Mẫu X", true);
        b = mk(9, 3, 12, 2, 0, 2, 2200, -90, 1); lost(b, "GIA", new BigDecimal("2068000000"), "Công ty Nhựa Mẫu Y", true);
        b = mk(10, 1, 8, 6, 1, 6, 2600, -20, 2); lost(b, null, null, null, false);
        b = mk(11, 1, 10, 5, 2, 5, 3900, 12, 2); closed(b, "KTG", "Không đủ công suất trong khung thời gian");

        // ---- GĐT1
        b = mk(12, 1, 18, 2, 1, 2, 6200, 35, 0); stage1(b, "g1-moi", 6);
        b = mk(13, 2, 26, 5, 2, 5, 9800, 41, 1); stage1(b, "g1-sobo", 2);
        b = mk(14, 3, 14, 0, 0, 0, 2800, 19, 2); stage1(b, "g1-quyet", -2);
        b.setPlanConfirmed(false);
        tasks.findByBidIdAndCodeIn(b.getId(), List.of("T0.1")).forEach(t -> { t.setStatus("TODO"); t.setDoneAt(null); });

        // ---- GĐT2 (rd, nm, vt)
        b = mk(15, 2, 18, 7, 0, 7, 5000, 30, 1); stage2(b, "DANG", "CHUA", "CHUA", 4);
        b = mk(16, 2, 24, 0, 0, 0, 7200, 26, 0); stage2(b, "CHOT", "CHO", "CHUA", 2);
        b = mk(17, 2, 28, 4, 3, 4, 9600, 27, 2); stage2(b, "CHOT", "CHOT", "DANG", 1);
        b = mk(18, 2, 30, 1, 1, 1, 9000, 22, 1); stage2(b, "CHOT", "DANG", "CHUA", -3);

        // ---- GĐT3
        b = mk(19, 2, 24, 0, 0, 0, 7200, 9, 0); stage3(b, "g3-lap", false, null, 0.85, 3);
        b = mk(20, 1, 10, 5, 2, 5, 4000, 14, 1); stage3(b, "g3-hq", true, "CHO", 0.87, 8);
        b = mk(21, 3, 14, 3, 0, 3, 2800, 6, 0); stage3(b, "g3-du", true, "XACNHAN", 0.85, -1);

        // ---- GĐT4
        b = mk(22, 4, 4, 2, 0, 2, 900, 5, 1); stage4(b, 0, 0.85, null);                    // < 1 ty: chi cap 2, cho cap 2
        b = mk(23, 2, 12, 3, 0, 3, 2400, 8, 0); stage4(b, 1, 0.86, null);                   // 1-3 ty: da duyet cap 2, cho cap 3
        b = mk(24, 1, 30, 1, 1, 1, 10500, 9, 2); stage4(b, 2, 0.891, "Chấp nhận biên thấp để vào thị trường Vùng B");  // >= 3 ty, cho cap 4
        b = mk(25, 2, 16, 0, 0, 0, 5400, 4, 0); stage4(b, -1, 1.018, null);                 // bi tra lai
        b = mk(26, 2, 14, 6, 1, 6, 5600, 3, 1); stage4(b, 9, 0.85, null);                   // duyet du, cho nop
        b = mk(27, 1, 16, 1, 1, 1, 5000, -2, 0); stage4(b, 10, 0.85, null);                 // da nop, cho ket qua

        seedLibrary();
        seedPrs();
        seedComments();
        if (bulk) seedBulk();
        log.info("Da tao du lieu mau: {} goi thau", bids.count());
    }

    // ============================================================ du lieu so luong lon (demo bao cao, dashboard)
    /**
     * Sinh them ~100 goi thau ngau nhien co dinh (seed co dinh => lan nao cung giong nhau):
     * ~70 goi lich su 18 thang (trung / truot / dong) va ~30 goi dang xu ly rai deu GĐT1-4.
     * 27 goi mau GT-nam-001..027 o tren giu nguyen de lam kich ban nghiep vu.
     */
    private void seedBulk() {
        Random r = new Random(2026);
        String[] lossReasons = {"KT", "GIA", "GIA", "NL", "HUY"};
        String[] rivals = {"Công ty Nhựa Mẫu Y", "Đối thủ Mẫu X", "Liên danh Phao Biển Mẫu Z", "Công ty Composite Mẫu W"};
        String[] closeNotes = {"Không đủ công suất trong khung thời gian", "Yêu cầu kỹ thuật ngoài năng lực sản phẩm",
                "Giá trần thấp, không đạt biên tối thiểu", "Trùng lịch giao hàng với hợp đồng lớn"};
        Map<Integer, Integer> seq = new HashMap<>();
        // ---- lich su: han nop tu 540 den 25 ngay truoc
        for (int i = 0; i < 70; i++) {
            int off = -25 - r.nextInt(515);
            Bid b = bulkBid(r, seq, off);
            double p = r.nextDouble();
            if (p < 0.46) {
                // goi trung gan day co the con dang lam sau thau
                String step = off > -120 ? new String[]{"5.3", "5.5", "5.6", "5.7", "5.8"}[r.nextInt(5)] : "5.8";
                won(b, step, 0.82 + r.nextInt(6) / 100.0);
            } else if (p < 0.82) {
                String reason = lossReasons[r.nextInt(lossReasons.length)];
                BigDecimal rival = "GIA".equals(reason) ? b.getEstValue().multiply(BigDecimal.valueOf(0.9 + r.nextInt(8) / 100.0)).setScale(-6, java.math.RoundingMode.HALF_UP) : null;
                lost(b, reason, rival, rivals[r.nextInt(rivals.length)], off < -40 || r.nextBoolean());
            } else {
                closed(b, "KTG", closeNotes[r.nextInt(closeNotes.length)]);
            }
            OffsetDateTime end = b.getSubmitDeadline().plusDays(12 + r.nextInt(8)).atStartOfDay().atOffset(now.getOffset());
            b.setUpdatedAt(end.isAfter(now) ? now.minusDays(1) : end);
        }
        // ---- dang xu ly: han nop 3 den 60 ngay toi
        String[] s1 = {"g1-moi", "g1-sobo", "g1-quyet"};
        String[][] s2 = {{"DANG", "CHUA", "CHUA"}, {"CHO", "DANG", "CHUA"}, {"CHOT", "CHO", "DANG"}, {"CHOT", "CHOT", "CHO"}};
        for (int i = 0; i < 32; i++) {
            int off = 3 + r.nextInt(58);
            Bid b = bulkBid(r, seq, off);
            int kind = i % 8;
            if (kind <= 1) stage1(b, s1[r.nextInt(3)], 2 + r.nextInt(8) - 3);
            else if (kind <= 3) { String[] c = s2[r.nextInt(s2.length)]; stage2(b, c[0], c[1], c[2], r.nextInt(10) - 2); }
            else if (kind <= 5) {
                int k = r.nextInt(3);
                stage3(b, k == 0 ? "g3-lap" : k == 1 ? "g3-hq" : "g3-du", k > 0, k == 0 ? null : k == 1 ? "CHO" : "XACNHAN", 0.83 + r.nextInt(5) / 100.0, r.nextInt(12) - 2);
            } else {
                int[] pg = {0, 0, 1, 2, -1, 9};
                stage4(b, pg[r.nextInt(pg.length)], 0.84 + r.nextInt(5) / 100.0, null);
            }
        }
        // ---- PR cho cac goi trung (sau thau) va 1 so goi dang lap HSDT
        String[][] prSt = {{"DA_DUYET", null}, {"DA_DUYET", null}, {"DA_GUI", null}, {"NHAP", null},
                {"LOI", "Mã vật tư HDPE-D315 chưa có trong danh mục Oracle"}, {"TU_CHOI", "Vượt ngân sách trung tâm chi phí CC-DT quý này"}};
        int n = 0;
        for (Bid b : bids.findAll(org.springframework.data.domain.Sort.by("code"))) {
            if (n >= 24 || !isBulk(b)) continue;
            if (!"TRUNG".equals(b.getStatus()) && !"g3-du".equals(b.getSubStatus())) continue;
            String[] s = prSt[n % prSt.length];
            pr(b, "PR-" + b.getCode().substring(3) + "-01", s[0], s[1], 10 + n);
            n++;
        }
        seedBulkLibrary();
        seedBulkComments(r);
    }

    /** Goi sinh hang loat (khong phai 27 goi mau): nam truoc, hoac so thu tu tu 101 */
    private boolean isBulk(Bid b) {
        String[] p = b.getCode().split("-");
        return Integer.parseInt(p[1]) < today.getYear() || Integer.parseInt(p[2]) >= 101;
    }

    /** 1 goi ngau nhien: cau hinh, so luong, chu dau tu, hinh thuc, vung, gia tri hop ly theo so luong */
    private Bid bulkBid(Random r, Map<Integer, Integer> seq, int deadlineOffset) {
        int cfg = 1 + r.nextInt(4);
        int qty = switch (cfg) { case 1 -> 6 + r.nextInt(25); case 2 -> 8 + r.nextInt(25); case 3 -> 6 + r.nextInt(20); default -> 2 + r.nextInt(6); };
        long unitM = switch (cfg) { case 1 -> 260; case 2 -> 330; case 3 -> 160; default -> 210; };
        long valueM = qty * (unitM + r.nextInt(80)) / 10 * 10;
        int year = today.minusDays(Math.max(25, -deadlineOffset + 30)).getYear();   // nam tao goi (giong mk)
        int no = seq.merge(year, 1, Integer::sum) + (year == today.getYear() ? 100 : 0);
        String code = String.format("GT-%d-%03d", year, no);
        int reg = r.nextInt(8);
        int inv = r.nextInt(10) < 7 ? reg : r.nextInt(8);   // phan lon chu dau tu cung vung
        int met = r.nextInt(10) < 5 ? 1 : r.nextInt(10) < 7 ? 0 : r.nextInt(4);
        return mk(code, cfg, qty, inv, met, reg, valueM, deadlineOffset, r.nextInt(3));
    }

    private void seedBulkLibrary() {
        Object[][] rows = {
                {"HS-003", "Giấy phép môi trường nhà máy", "PHAP_LY", "Sở TN&MT Mẫu", today.plusDays(410)},
                {"HS-004", "Điều lệ công ty, quyết định bổ nhiệm", "PHAP_LY", "Siam Brothers", null},
                {"HS-006", "ISO 14001:2015 — Hệ thống quản lý môi trường", "CHUNG_CHI", "Tổ chức chứng nhận Mẫu", today.plusDays(52)},
                {"HS-007", "ISO 45001:2018 — An toàn sức khỏe nghề nghiệp", "CHUNG_CHI", "Tổ chức chứng nhận Mẫu", today.plusDays(18)},
                {"HS-008", "Chứng nhận sản phẩm phao HDPE theo TCVN", "CHUNG_CHI", "Trung tâm Kiểm định Mẫu", today.plusDays(95)},
                {"HS-012", "Kết quả thử va đập, chịu sóng cấp 9", "CHUNG_CHI", "Viện Cơ học Mẫu", today.minusDays(20)},
                {"HS-013", "Chứng nhận hạt nhựa thực phẩm (không độc hại thủy sản)", "CHUNG_CHI", "Phòng thí nghiệm Mẫu", today.plusDays(33)},
                {"HS-022", "Hợp đồng tương tự: 30 lồng 8x8 — Vùng Mẫu D (2025)", "HD_TT", "Tập đoàn nuôi biển Mẫu D", null},
                {"HS-023", "Hợp đồng tương tự: 12 đoạn lối đi nổi — Vùng Mẫu C (2024)", "HD_TT", "HTX Thủy sản Mẫu C", null},
                {"HS-024", "Hợp đồng tương tự: module sân khấu phao (2025)", "HD_TT", "Công ty Du lịch Mẫu", null},
                {"HS-031", "Báo cáo tài chính kiểm toán 2024", "TAI_CHINH", "Công ty kiểm toán Mẫu", null},
                {"HS-032", "Xác nhận không nợ thuế", "TAI_CHINH", "Chi cục Thuế Mẫu", today.plusDays(12)},
                {"HS-033", "Cam kết tín dụng ngân hàng", "TAI_CHINH", "Ngân hàng Mẫu", today.plusDays(70)},
                {"HS-041", "Chứng chỉ thợ hàn nhiệt HDPE", "NHAN_SU", "Trung tâm đào tạo Mẫu", today.minusDays(2)},
                {"HS-042", "Chứng chỉ an toàn lặn, thi công trên biển", "NHAN_SU", "Trung tâm đào tạo Mẫu", today.plusDays(140)},
        };
        for (Object[] r : rows) {
            CapabilityDoc d = new CapabilityDoc();
            d.setCode((String) r[0]);
            d.setName((String) r[1]);
            d.setCategory((String) r[2]);
            d.setIssuer((String) r[3]);
            d.setExpiryDate((LocalDate) r[4]);
            d.setIssuedAt(today.minusDays(400));
            d.setUpdatedBy(uid.get("vtson"));
            docs.save(d);
        }
    }

    private void seedBulkComments(Random r) {
        String[][] talk = {
                {"ttb", "Ưu tiên gói này, chủ đầu tư quen, cần nộp sớm 2 ngày."},
                {"nva", "Đã liên hệ chủ đầu tư xin bản đồ độ sâu."},
                {"lvc", "Bản vẽ R2 đã cập nhật phương án neo 6 điểm."},
                {"pvd", "Nhà máy có thể tăng ca 3 trong tháng tới."},
                {"hve", "Đường vào cảng hẹp, cần xe 9m cho chặng cuối."},
                {"giamdoc", "Kiểm tra lại chi phí vận chuyển trước khi trình."},
        };
        bids.findAll(org.springframework.data.domain.Sort.by("code")).stream().filter(b -> "DANG".equals(b.getStatus()) && isBulk(b)).limit(15).forEach(b -> {
            int k = 1 + r.nextInt(3);
            for (int i = 0; i < k; i++) {
                String[] t = talk[r.nextInt(talk.length)];
                comment(b, t[0], t[1], k - i);
            }
        });
    }

    // ============================================================ tao goi
    private Bid mk(int n, int cfg, int qty, int inv, int met, int reg, long valueM, int deadlineOffset, int owner) {
        return mk(String.format("GT-%d-%03d", today.getYear(), n), cfg, qty, inv, met, reg, valueM, deadlineOffset, owner);
    }

    private Bid mk(String code, int cfg, int qty, int inv, int met, int reg, long valueM, int deadlineOffset, int owner) {
        Bid b = new Bid();
        b.setCode(code);
        b.setName("Cung cấp phao HDPE cho " + qty + " " + PRODUCT_NAME[cfg] + " — " + ref.name("REGION", REG[reg]));
        b.setProductCode(PRODUCT[cfg]);
        b.setQuantity(qty);
        b.setInvestorCode(INV[inv]);
        b.setMethodCode(MET[met]);
        b.setRegionCode(REG[reg]);
        b.setEstValue(BigDecimal.valueOf(valueM * 1_000_000L));
        b.setSubmitDeadline(today.plusDays(deadlineOffset));
        Long o = uid.get(OWNERS[owner]);
        b.setOwnerId(o);
        b.setDepartmentId(users.findById(o).orElseThrow().getDepartmentId());
        b.setCreatedBy(o);
        int age = Math.max(25, -deadlineOffset + 30);
        b.setCreatedAt(now.minusDays(age));
        b.setUpdatedAt(now.minusDays(1));
        b.setPlanConfirmed(true);
        b.setStage(1);
        b.setSubStatus("g1-moi");
        bids.save(b);
        plan.generate(b, null);
        done(b, "T0.1");
        act(b, o, "Tạo gói thầu", b.getName(), age);
        return b;
    }

    private void logStages(Bid b, int upTo, boolean closeLast) {
        int[] dur = {0, 4, 12, 8, 5, 0};
        OffsetDateTime t = b.getCreatedAt();
        for (int s = 1; s <= upTo; s++) {
            BidStageLog l = new BidStageLog();
            l.setBidId(b.getId());
            l.setStage(s);
            l.setEnteredAt(t);
            t = t.plusDays(dur[s] + (b.getId() % 3));
            if (s < upTo || closeLast) l.setLeftAt(t.isAfter(now) ? now.minusHours(2) : t);
            stageLogs.save(l);
        }
        b.setStage(upTo);
    }

    private void done(Bid b, String... codes) {
        for (BidTask t : tasks.findByBidIdAndCodeIn(b.getId(), Arrays.asList(codes))) {
            t.setStatus("DONE");
            t.setDoneAt(t.getDueDate() == null ? now.minusDays(1) : t.getDueDate().atStartOfDay().atOffset(now.getOffset()));
            t.setDoneBy(t.getAssigneeId());
        }
    }

    private void doneStages(Bid b, int belowStage) {
        tasks.findByBidIdOrderBySortAsc(b.getId()).stream().filter(t -> t.getStage() < belowStage && t.isOpen()).forEach(t -> {
            t.setStatus("DONE");
            t.setDoneAt(t.getDueDate() == null ? now.minusDays(2) : t.getDueDate().atStartOfDay().atOffset(now.getOffset()));
            t.setDoneBy(t.getAssigneeId());
        });
    }

    private void act(Bid b, Long who, String action, String detail, int daysAgo) {
        BidActivity a = new BidActivity();
        a.setBidId(b.getId());
        a.setActorId(who);
        a.setAction(action);
        a.setDetail(detail);
        a.setCreatedAt(now.minusDays(daysAgo));
        activities.save(a);
    }

    // ============================================================ tung giai doan
    private void screening(Bid b) {
        Map<String, Object> ans = Maps.of("k1", true, "k2", true, "k3", true, "k4", true, "k5", b.getId() % 2 == 0, "k6", true);
        int score = b.getId() % 2 == 0 ? 100 : 90;
        b.setScreening(Maps.of("answers", ans, "score", score, "pass", 70, "drop", 40, "mustFail", List.of(), "recommend", "Nên tham gia",
                "legal", "Bảo lãnh dự thầu 1%, hiệu lực 120 ngày", "warrantyMonths", 24, "by", ref.userName(b.getOwnerId()), "at", b.getCreatedAt().plusDays(2).toString()));
    }

    private void stage1(Bid b, String sub, int dueIn) {
        logStages(b, 1, false);
        b.setSubStatus(sub);
        b.setStageDue(today.plusDays(dueIn));
        if (!"g1-moi".equals(sub)) done(b, "T1.1");
        if ("g1-quyet".equals(sub)) { screening(b); done(b, "T1.2", "T1.3", "T1.4"); }
    }

    private Map<String, Object> rdResult(Bid b) {
        int q = b.getQuantity();
        List<Map<String, Object>> bom = List.of(
                Maps.of("code", "HDPE-D315", "name", "Ống phao HDPE PE100 D315 SDR17", "uom", "m", "qty", q * 48),
                Maps.of("code", "HDPE-D250", "name", "Ống tay vịn HDPE D250", "uom", "m", "qty", q * 32),
                Maps.of("code", "BRK-INOX", "name", "Đai kẹp, bulông inox 304", "uom", "bộ", "qty", q * 16),
                Maps.of("code", "NEO-BT", "name", "Khối neo bê tông 3 tấn", "uom", "khối", "qty", q * 4),
                Maps.of("code", "DAY-NEO", "name", "Dây neo PP D40", "uom", "m", "qty", q * 120));
        return Maps.of("drawing", "BV-" + b.getCode().substring(8) + "-R2", "bom", bom, "weightKg", q * 1307, "note", "Phương án neo 4 điểm");
    }

    private Map<String, Object> nmResult(Bid b) {
        int q = b.getQuantity();
        double cap = 1 + (q % 4) * 0.25;
        int days = (int) Math.ceil(q / cap), res = (int) Math.ceil(0.2 * days);
        return Maps.of("capacityPerDay", cap, "shifts", 2, "productionDays", days, "reserveDays", res, "note", "Dự phòng 20%");
    }

    private Map<String, Object> vtResult(Bid b) {
        int q = b.getQuantity();
        int trucks = 2 + Math.max(2, Math.round(q / 15f));
        return Maps.of("trucks", trucks, "trips", trucks * 2, "km", 70 + (q % 7) * 12 + 36, "transportDays", 4, "note", "Xe đầu kéo + rơ moóc 13m");
    }

    private void card(Bid b, String unit, String st, int daysAgo) {
        BidUnitCard c = new BidUnitCard();
        c.setBidId(b.getId());
        c.setUnit(unit);
        c.setStatus(st);
        c.setAssigneeId(ref.firstUserOfRole(unit, null));
        if (!"CHUA".equals(st)) {
            c.setRequestedAt(now.minusDays(daysAgo + 6));
            c.setRequestedBy(b.getOwnerId());
            c.setDueDate(today.minusDays(daysAgo));
        }
        if ("CHO".equals(st) || "CHOT".equals(st)) {
            c.setSentAt(now.minusDays(daysAgo + 2 - (b.getId() % 3 == 0 ? 3 : 0)));
            c.setResult("rd".equals(unit) ? rdResult(b) : "nm".equals(unit) ? nmResult(b) : vtResult(b));
        }
        if ("CHOT".equals(st)) {
            c.setLockedAt(now.minusDays(daysAgo));
            c.setLockedBy(b.getOwnerId());
        }
        cards.save(c);
        plan.reassignRole(b.getId(), unit, c.getAssigneeId());
    }

    private void stage2(Bid b, String rd, String nm, String vt, int dueIn) {
        screening(b);
        logStages(b, 2, false);
        b.setSubStatus("g2");
        b.setStageDue(today.plusDays(dueIn));
        doneStages(b, 2);
        card(b, "rd", rd, 10);
        card(b, "nm", nm, 5);
        card(b, "vt", vt, 2);
        if (!"CHUA".equals(rd)) done(b, "T2.1a");
        if ("CHO".equals(rd) || "CHOT".equals(rd)) done(b, "T2.1b", "T2.1c");
        if ("CHOT".equals(rd)) done(b, "T2.1d");
        if (!"CHUA".equals(nm)) done(b, "T2.2a");
        if ("CHO".equals(nm) || "CHOT".equals(nm)) done(b, "T2.2b");
        if ("CHOT".equals(nm)) done(b, "T2.2c");
        if (!"CHUA".equals(vt)) done(b, "T2.3a");
        if ("DANG".equals(rd)) {
            BidTask t = tasks.findByBidIdAndCodeIn(b.getId(), List.of("T2.1b")).get(0);
            if (b.getId() % 2 == 0) { t.setStatus("BLOCKED"); t.setNote("Chờ chủ đầu tư gửi bản đồ độ sâu khu vực lắp ráp"); }
        }
    }

    private void priceAndCost(Bid b, boolean locked, String costStatus, double costRatio, String explanation) {
        BigDecimal v = b.getEstValue();
        BigDecimal unit = v.multiply(BigDecimal.valueOf(0.92)).divide(BigDecimal.valueOf(b.getQuantity()), 0, java.math.RoundingMode.HALF_UP);
        BigDecimal rest = v.subtract(unit.multiply(BigDecimal.valueOf(b.getQuantity())));
        BidPrice p = new BidPrice();
        p.setBidId(b.getId());
        p.setVersion(locked ? 2 : 1);
        p.setItems(List.of(
                Maps.of("name", "Cung cấp " + ref.name("PRODUCT", b.getProductCode()) + " phao HDPE hoàn chỉnh", "unit", "bộ", "qty", b.getQuantity(), "unitPrice", unit),
                Maps.of("name", "Vận chuyển, lắp đặt, hạ thủy", "unit", "gói", "qty", 1, "unitPrice", rest)));
        p.setTotal(v);
        p.setLocked(locked);
        p.setUpdatedBy(b.getOwnerId());
        prices.save(p);
        if (costStatus == null) return;
        double[] w = {0.61, 0.12, 0.07, 0.06, 0.05, 0.03, 0.02, 0.04};
        String[] g = {"A", "B", "C", "D", "E", "F", "G", "H"};
        List<Map<String, Object>> rows = new ArrayList<>();
        BigDecimal total = v.multiply(BigDecimal.valueOf(costRatio));
        for (int i = 0; i < 8; i++) {
            rows.add(Maps.of("group", g[i], "name", ref.name("COST", g[i]), "unit", "gói", "qty", 1,
                    "unitPrice", total.multiply(BigDecimal.valueOf(w[i])).setScale(0, java.math.RoundingMode.HALF_UP)));
        }
        BidCost c = new BidCost();
        c.setBidId(b.getId());
        c.setRows(rows);
        c.setStatus(costStatus);
        c.setPriceVersion(p.getVersion());
        c.setExplanation(explanation);
        if ("XACNHAN".equals(costStatus)) {
            c.setConfirmedBy(uid.get("ttb"));
            c.setConfirmedAt(now.minusDays(3));
        }
        costs.save(c);
    }

    private void throughStage2(Bid b) {
        screening(b);
        card(b, "rd", "CHOT", 30);
        card(b, "nm", "CHOT", 25);
        card(b, "vt", "CHOT", 20);
    }

    private void stage3(Bid b, String sub, boolean locked, String costStatus, double ratio, int dueIn) {
        throughStage2(b);
        logStages(b, 3, false);
        b.setSubStatus(sub);
        b.setStageDue(today.plusDays(dueIn));
        doneStages(b, 3);
        priceAndCost(b, locked, costStatus, ratio, null);
        if (locked) done(b, "T3.3a");
        if (costStatus != null) done(b, "T3.4");
        if (!"g3-lap".equals(sub)) done(b, "T3.1a", "T3.1b", "T3.1c", "T3.1d", "T3.2a", "T3.2b", "T3.2c", "T3.3b");
        if ("g3-du".equals(sub)) done(b, "T3.5");
        if ("g3-lap".equals(sub)) done(b, "T3.1a", "T3.1b", "T3.2a");
    }

    /** progress: 0 = cho cap dau; 1,2 = da duyet n cap; -1 = tra lai; 9 = duyet du cho nop; 10 = da nop */
    private void stage4(Bid b, int progress, double ratio, String explanation) {
        throughStage2(b);
        logStages(b, 4, false);
        doneStages(b, 4);
        priceAndCost(b, true, "XACNHAN", ratio, explanation);
        b.setStageDue(b.getSubmitDeadline());
        BigDecimal v = b.getEstValue();
        var rule = wf.ruleFor(b, v);
        List<Integer> levels = new ArrayList<>();
        if (rule.isNeedL2()) levels.add(2);
        if (rule.isNeedL3()) levels.add(3);
        if (rule.isNeedL4()) levels.add(4);
        Map<Integer, String> role = Map.of(2, "tb", 3, "gd", 4, "ct");
        Map<Integer, String> user = Map.of(2, "ttb", 3, "giamdoc", 4, "chutich");
        int doneN = progress >= 9 ? levels.size() : Math.max(progress, 0);
        OffsetDateTime t = now.minusDays(6);
        for (int i = 0; i < levels.size(); i++) {
            int lv = levels.get(i);
            BidApproval a = new BidApproval();
            a.setBidId(b.getId());
            a.setRound(1);
            a.setLevel(lv);
            a.setApproverRole(role.get(lv));
            a.setCreatedAt(now.minusDays(6));
            if (i < doneN) {
                a.setStatus("APPROVED");
                a.setActivatedAt(t);
                t = t.plusHours(20 + lv * 6L);
                a.setActedAt(t);
                a.setApproverId(uid.get(user.get(lv)));
                a.setComment("Đồng ý");
                done(b, "T4." + (lv - 1));
            } else if (i == doneN && progress >= 0 && progress < 9) {
                a.setStatus("PENDING");
                a.setActivatedAt(t);
                b.setSubStatus("g4-c" + lv);
            } else if (progress == -1 && i == 0) {
                a.setStatus("RETURNED");
                a.setActivatedAt(t);
                a.setActedAt(t.plusHours(18));
                a.setApproverId(uid.get("ttb"));
                a.setComment("Biên dự kiến âm, chưa có giải trình; điều chỉnh chi phí hoặc giá rồi trình lại");
            } else {
                a.setStatus(progress == -1 ? "SKIPPED" : "WAITING");
            }
            approvals.save(a);
        }
        for (int lv = 2; lv <= 4; lv++) if (!levels.contains(lv)) plan.skip(b.getId(), "T4." + (lv - 1));
        if (progress == -1) {
            b.setSubStatus("g4-tra");
            costs.findById(b.getId()).ifPresent(c -> c.setStatus("CHO"));
            tasks.findByBidIdAndCodeIn(b.getId(), List.of("T3.5", "T3.6")).forEach(x -> { x.setStatus("TODO"); x.setDoneAt(null); });
        }
        if (progress == 9) b.setSubStatus("g4-nop");
        if (progress == 10) {
            b.setSubStatus("g4-danop");
            b.setResult(Maps.of("submittedAt", b.getSubmitDeadline().toString(), "channel", "Hệ thống mạng đấu thầu quốc gia", "note", null));
            b.setStageDue(today.plusDays(10));
            done(b, "T4.4");
        }
    }

    private void lost(Bid b, String reason, BigDecimal rivalPrice, String rival, boolean analysed) {
        stage4(b, 10, 0.86, null);
        stageLogs.findFirstByBidIdAndLeftAtIsNullOrderByEnteredAtDesc(b.getId()).ifPresent(l -> l.setLeftAt(now.minusDays(5)));
        b.setStatus("TRUOT");
        Map<String, Object> r = new LinkedHashMap<>(b.getResult());
        r.put("win", false);
        r.put("resultDate", b.getSubmitDeadline().plusDays(15).toString());
        b.setResult(r);
        done(b, "T4.5");
        if (analysed) {
            b.setSubStatus("truot");
            b.setReason(ref.name("REASON", reason));
            b.setAnalysis(Maps.of("reasonCode", reason, "reason", ref.name("REASON", reason), "rivalName", rival, "rivalPrice", rivalPrice,
                    "lessons", "KT".equals(reason) ? "Bổ sung thuyết minh biện pháp lắp ráp, chứng chỉ vật liệu" : "Rà soát chi phí vận chuyển, đàm phán giá hạt nhựa"));
        } else {
            b.setSubStatus("truot-cho");
            b.setStageDue(today.plusDays(3));
        }
    }

    private void closed(Bid b, String reason, String note) {
        logStages(b, 1, true);
        screening(b);
        b.setStatus("DONG");
        b.setSubStatus("dong");
        b.setReason(ref.name("REASON", reason) + " · " + note);
        done(b, "T1.1", "T1.2", "T1.3", "T1.4", "T1.5");
        tasks.findByBidIdOrderBySortAsc(b.getId()).stream().filter(BidTask::isOpen).forEach(t -> t.setStatus("SKIPPED"));
    }

    private void won(Bid b, String lastStep, double ratio) {
        stage4(b, 10, ratio, null);
        stageLogs.findFirstByBidIdAndLeftAtIsNullOrderByEnteredAtDesc(b.getId()).ifPresent(l -> l.setLeftAt(b.getSubmitDeadline().plusDays(12).atStartOfDay().atOffset(now.getOffset())));
        BidStageLog l5 = new BidStageLog();
        l5.setBidId(b.getId());
        l5.setStage(5);
        l5.setEnteredAt(b.getSubmitDeadline().plusDays(12).atStartOfDay().atOffset(now.getOffset()));
        stageLogs.save(l5);
        b.setStatus("TRUNG");
        b.setStage(5);
        BigDecimal winPrice = b.getEstValue();
        Map<String, Object> r = new LinkedHashMap<>(b.getResult());
        r.put("win", true);
        r.put("resultDate", b.getSubmitDeadline().plusDays(12).toString());
        r.put("winPrice", winPrice);
        b.setResult(r);
        done(b, "T4.5");
        LocalDate start = b.getSubmitDeadline().plusDays(40);
        int days = (int) Math.ceil(b.getQuantity() / (1 + (b.getQuantity() % 4) * 0.25));
        Map<String, Map<String, Object>> data = Map.of(
                "5.1", Maps.of("resultDate", r.get("resultDate"), "winPrice", winPrice),
                "5.2", Maps.of("rounds", 2, "agreedPrice", winPrice, "note", "Giữ giá, điều chỉnh tiến độ giao 3 đợt"),
                "5.3", Maps.of("contractNo", "HĐ-" + b.getCode().substring(3), "contractValue", winPrice, "signedAt", b.getSubmitDeadline().plusDays(30).toString(),
                        "guaranteeAmount", winPrice.multiply(BigDecimal.valueOf(0.1)).setScale(0, java.math.RoundingMode.HALF_UP)),
                "5.4", Maps.of("handoverAt", b.getSubmitDeadline().plusDays(33).toString(), "note", "Bàn giao hồ sơ kỹ thuật cho Nhà máy, Vận tải, QA/QC"),
                "5.5", Maps.of("productionStart", start.toString(), "productionEnd", start.plusDays(days).toString(), "deliveries", 3),
                "5.6", Maps.of("batchesDone", 3, "batchesTotal", 3, "note", "Đợt 2 chậm 2 ngày do thời tiết"),
                "5.7", Maps.of("acceptanceAt", start.plusDays(days + 10).toString(), "certificate", "CC-CL-" + b.getCode().substring(8), "warrantyMonths", 24),
                "5.8", Maps.of("actualCost", winPrice.multiply(BigDecimal.valueOf(ratio + 0.01)).setScale(0, java.math.RoundingMode.HALF_UP),
                        "lessons", "Đặt hạt nhựa sớm 30 ngày để giữ giá; tăng 1 xe ở đợt cao điểm"));
        String sub = "g5-tt";
        for (BidView.PostStep s : BidView.POST_STEPS) {
            if (s.code().compareTo(lastStep) > 0) break;
            BidPostStep p = new BidPostStep();
            p.setBidId(b.getId());
            p.setStepCode(s.code());
            p.setStatus("DONE");
            p.setData(data.get(s.code()));
            p.setDoneBy("5.8".equals(s.code()) ? uid.get("ttb") : b.getOwnerId());
            p.setDoneAt(now.minusDays(Math.max(1, 8 - Integer.parseInt(s.code().substring(2)))));
            posts.save(p);
            sub = s.nextSub();
        }
        b.setSubStatus(sub);
        b.setStageDue("g5-xong".equals(sub) ? null : today.plusDays("5.5".equals(lastStep) ? -2 : 4));
        if ("g5-xong".equals(sub)) stageLogs.findFirstByBidIdAndLeftAtIsNullOrderByEnteredAtDesc(b.getId()).ifPresent(l -> l.setLeftAt(now.minusDays(10)));
    }

    // ============================================================ thu vien, PR, trao doi
    private void seedLibrary() {
        Object[][] rows = {
                {"HS-001", "Giấy chứng nhận đăng ký doanh nghiệp", "PHAP_LY", "Sở KH&ĐT", null},
                {"HS-002", "Hồ sơ năng lực công ty 2026", "PHAP_LY", "Siam Brothers", today.plusDays(200)},
                {"HS-005", "ISO 9001:2015 — Hệ thống quản lý chất lượng", "CHUNG_CHI", "Tổ chức chứng nhận Mẫu", today.plusDays(320)},
                {"HS-009", "Chứng chỉ vật liệu HDPE PE100 (MFI 0,05–0,1)", "CHUNG_CHI", "Phòng thí nghiệm Mẫu", today.plusDays(7)},
                {"HS-010", "Chứng nhận hợp quy phao nuôi biển", "CHUNG_CHI", "Trung tâm Kiểm định Mẫu", today.minusDays(4)},
                {"HS-011", "Kết quả thử lực kéo neo", "CHUNG_CHI", "Phòng thí nghiệm Mẫu", today.plusDays(25)},
                {"HS-020", "Hợp đồng tương tự: 20 lồng 8x8 — Vùng Mẫu B (2025)", "HD_TT", "Sở NN&PTNT Mẫu B", null},
                {"HS-021", "Hợp đồng tương tự: 16 lồng 4x4 — Vùng Mẫu A (2025)", "HD_TT", "Ban QLDA Thủy sản Mẫu A", null},
                {"HS-030", "Báo cáo tài chính kiểm toán 2025", "TAI_CHINH", "Công ty kiểm toán Mẫu", today.plusDays(150)},
                {"HS-040", "Danh sách nhân sự chủ chốt, chứng chỉ hành nghề", "NHAN_SU", "Siam Brothers", today.plusDays(45)},
        };
        for (Object[] r : rows) {
            CapabilityDoc d = new CapabilityDoc();
            d.setCode((String) r[0]);
            d.setName((String) r[1]);
            d.setCategory((String) r[2]);
            d.setIssuer((String) r[3]);
            d.setExpiryDate((LocalDate) r[4]);
            d.setIssuedAt(today.minusDays(300));
            d.setUpdatedBy(uid.get("vtson"));
            docs.save(d);
        }
    }

    private void seedPrs() {
        String[][] spec = {{"001", "DA_DUYET", null}, {"002", "DA_DUYET", null}, {"004", "DA_GUI", null}, {"005", "NHAP", null},
                {"024", "LOI", "Sai định dạng ngày cần hàng ở dòng 5"}, {"023", "TU_CHOI", "Thiếu trung tâm chi phí ở dòng 3"}, {"021", "NHAP", null}};
        for (String[] s : spec) {
            Bid b = bids.findByCode("GT-" + today.getYear() + "-" + s[0]).orElse(null);
            if (b == null) continue;
            pr(b, "PR-" + s[0] + "-01", s[1], s[2], 20);
        }
    }

    /** 1 PR tu BOM the R&D da chot cua goi */
    private void pr(Bid b, String code, String status, String err, int needInDays) {
        {
            String[] s = {null, status, err};
            PurchaseRequest p = new PurchaseRequest();
            p.setBidId(b.getId());
            p.setCode(code);
            p.setName("Ống phao HDPE D315, D250 và phụ kiện");
            p.setStatus(s[1]);
            p.setErrorMsg(s[2]);
            p.setNeedBy(today.plusDays(needInDays));
            p.setCreatedBy(uid.get("ptlan"));
            if (!"NHAP".equals(s[1])) p.setExportedAt(now.minusDays(3));
            if ("DA_DUYET".equals(s[1])) p.setOracleRef("REQ-" + (40000 + b.getId()));
            prs.save(p);
            int n = 1;
            BidUnitCard rd = cards.findByBidIdAndUnit(b.getId(), "rd").orElse(null);
            @SuppressWarnings("unchecked") List<Map<String, Object>> bom = rd == null || rd.getResult() == null ? List.of() : (List<Map<String, Object>>) rd.getResult().get("bom");
            long[] price = {185000, 142000, 95000, 2100000, 18000};
            for (Map<String, Object> l : bom) {
                PrLine x = new PrLine();
                x.setPrId(p.getId());
                x.setLineNo(n);
                x.setItemCode((String) l.get("code"));
                x.setDescription((String) l.get("name"));
                x.setUom((String) l.get("uom"));
                x.setQuantity(new BigDecimal(l.get("qty").toString()));
                x.setUnitPrice(BigDecimal.valueOf(price[(n - 1) % price.length]));
                x.setCostCenter("CC-DT");
                prLines.save(x);
                n++;
            }
            if (!"NHAP".equals(s[1])) done(b, "P.1", "P.2");
            else done(b, "P.1");
        }
    }

    private void seedComments() {
        bids.findByCode("GT-" + today.getYear() + "-016").ifPresent(b -> {
            comment(b, "ttb", "Gói này cần chốt công suất trước thứ Sáu để kịp lập giá.", 3);
            comment(b, "nva", "Đã nhắc Nhà máy, anh Dũng hẹn gửi trong ngày mai.", 2);
            comment(b, "pvd", "Đã gửi công suất 2 ca, dự phòng 20%.", 1);
        });
        bids.findByCode("GT-" + today.getYear() + "-024").ifPresent(b -> comment(b, "giamdoc", "Đồng ý trình Chủ tịch, lưu ý biên thấp.", 1));
        // vai thong bao mau cho tung vai
        bids.findByCode("GT-" + today.getYear() + "-014").ifPresent(b ->
                notify.notify(ref.usersOfRole("tb"), b.getCode() + " · Quá hạn quyết định tham gia", "Quá hạn 2 ngày", "/bids/" + b.getCode() + "#gdt1", "danger"));
        bids.findByCode("GT-" + today.getYear() + "-015").ifPresent(b ->
                notify.notify(ref.usersOfRole("rd"), b.getCode() + " · Yêu cầu bóc tách mới", "Gửi bản vẽ và BOM", "/bids/" + b.getCode() + "#gdt2-rnd", "info"));
        bids.findByCode("GT-" + today.getYear() + "-016").ifPresent(b ->
                notify.notifyUser(b.getOwnerId(), b.getCode() + " · Nhà máy đã gửi công suất", "Chờ bạn chốt công suất", "/bids/" + b.getCode() + "#gdt2-nm", "warning"));
        bids.findByCode("GT-" + today.getYear() + "-024").ifPresent(b ->
                notify.notify(ref.usersOfRole("ct"), b.getCode() + " · Chờ bạn duyệt cấp 4", b.getName(), "/bids/" + b.getCode() + "#gdt4", "warning"));
        notify.notify(ref.usersOfRole("qc"), "Chứng chỉ HDPE PE100 sắp hết hạn", "HS-009 còn 7 ngày", "/library", "warning");
        notify.notify(ref.usersOfRole("mh"), "PR-024-01 đồng bộ Oracle lỗi", "Sai định dạng ngày cần hàng ở dòng 5", "/pr", "danger");
        notify.notify(ref.usersOfRole("it"), "Tài khoản bị khóa: Nguyễn Thị Oanh", "Khóa do nhập sai mật khẩu nhiều lần", "/admin/users", "warning");
    }

    private void comment(Bid b, String user, String text, int daysAgo) {
        BidComment c = new BidComment();
        c.setBidId(b.getId());
        c.setAuthorId(uid.get(user));
        c.setText(text);
        c.setCreatedAt(now.minusDays(daysAgo));
        comments.save(c);
    }
}
