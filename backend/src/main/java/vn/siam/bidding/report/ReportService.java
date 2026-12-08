package vn.siam.bidding.report;

import org.springframework.stereotype.Service;
import vn.siam.bidding.bid.*;
import vn.siam.bidding.bid.BidRepos.*;
import vn.siam.bidding.catalog.RefData;
import vn.siam.bidding.common.ApiException;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.iam.User;
import vn.siam.bidding.library.CapabilityDocRepo;
import vn.siam.bidding.library.LibraryController;
import vn.siam.bidding.pr.PrController;
import vn.siam.bidding.pr.PrLine;
import vn.siam.bidding.pr.PrRepos.PrLineRepo;
import vn.siam.bidding.pr.PrRepos.PrRepo;
import vn.siam.bidding.pr.PurchaseRequest;
import vn.siam.bidding.report.ReportResult.Col;
import vn.siam.bidding.security.AccessService;
import vn.siam.bidding.security.AccessService.Ctx;
import vn.siam.bidding.security.AccessService.Level;
import vn.siam.bidding.security.AuthUser;
import vn.siam.bidding.task.PlanService;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.temporal.ChronoUnit;
import java.util.*;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * 9 bao cao chuan. Moi bao cao:
 *  - chi tinh tren goi thuoc vung du lieu cua nguoi xem;
 *  - cot / so lieu tien chi hien khi co quyen khu Gia (gdt3-gia), hieu qua khi co quyen gdt3-hq (co "chi goi minh").
 */
@Service
public class ReportService {
    private final BidRepo bids;
    private final BidUnitCardRepo cards;
    private final BidPriceRepo prices;
    private final BidCostRepo costs;
    private final BidApprovalRepo approvals;
    private final BidPostStepRepo posts;
    private final BidTaskRepo tasks;
    private final BidStageLogRepo stageLogs;
    private final PrRepo prs;
    private final PrLineRepo prLines;
    private final CapabilityDocRepo docs;
    private final AccessService access;
    private final BidService bidService;
    private final BidView views;
    private final PlanService plan;
    private final RefData ref;

    public ReportService(BidRepo bids, BidUnitCardRepo cards, BidPriceRepo prices, BidCostRepo costs, BidApprovalRepo approvals,
                         BidPostStepRepo posts, BidTaskRepo tasks, BidStageLogRepo stageLogs, PrRepo prs, PrLineRepo prLines,
                         CapabilityDocRepo docs, AccessService access, BidService bidService, BidView views, PlanService plan, RefData ref) {
        this.bids = bids;
        this.cards = cards;
        this.prices = prices;
        this.costs = costs;
        this.approvals = approvals;
        this.posts = posts;
        this.tasks = tasks;
        this.stageLogs = stageLogs;
        this.prs = prs;
        this.prLines = prLines;
        this.docs = docs;
        this.access = access;
        this.bidService = bidService;
        this.views = views;
        this.plan = plan;
        this.ref = ref;
    }

    public ReportResult run(AuthUser u, String code, Map<String, String> p) {
        Ctx ac = access.ctx(u);
        List<Bid> scope = filtered(bids.findAll().stream().filter(ac::sees).toList(), p);
        boolean money = access.can(u, "gdt3-gia", Level.VIEW);
        ReportResult.Builder b = switch (code) {
            case "OVERVIEW" -> overview(ac, scope, money);
            case "BID_GRID" -> grid(ac, scope, p);
            case "WIN_RATE" -> winRate(scope, money, p);
            case "STAGE_TIME" -> stageTime(scope);
            case "APPROVAL_TIME" -> approvalTime(scope);
            case "WORKLOAD" -> workload(scope);
            case "PRODUCTION_LOAD" -> production(scope);
            case "PR_STATUS" -> prStatus(ac, scope);
            case "CAPABILITY_EXPIRY" -> capability(p);
            case "MONTHLY_ACTIVITY" -> monthly(scope, money, p);
            case "INVESTOR_SUMMARY" -> byDimension("INVESTOR_SUMMARY", "Tổng hợp theo chủ đầu tư", "Chủ đầu tư", scope, money,
                    x -> ref.names("INVESTOR").getOrDefault(x.getInvestorCode(), Optional.ofNullable(x.getInvestorCode()).orElse("—")));
            case "REGION_PRODUCT" -> regionProduct(scope, money);
            case "DEADLINE_SCHEDULE" -> deadlines(ac, scope, p);
            default -> throw ApiException.notFound("Không có báo cáo " + code);
        };
        if (!money && !"CAPABILITY_EXPIRY".equals(code) && !"PR_STATUS".equals(code))
            b.note("Số liệu tiền được ẩn theo quyền của vai " + BidView.roleLabel(u.roleCode()) + ".");
        b.note("Phạm vi dữ liệu: " + scopeLabel(ac) + ". " + scope.size() + " gói trong phạm vi sau khi lọc.");
        b.params(new LinkedHashMap<>(p));
        return b.build(u.fullName());
    }

    private static String scopeLabel(Ctx ac) {
        String t = switch (ac.scope.type()) {
            case "ALL" -> "Tất cả gói";
            case "DEPT" -> "Gói của phòng ban";
            case "OWN" -> "Chỉ gói mình phụ trách / tham gia";
            default -> "Không xem gói";
        };
        List<String> f = new ArrayList<>();
        if (!ac.scope.regions().isEmpty()) f.add("vùng " + String.join(", ", ac.scope.regions()));
        if (!ac.scope.investors().isEmpty()) f.add("chủ đầu tư " + String.join(", ", ac.scope.investors()));
        if (!ac.scope.methods().isEmpty()) f.add("hình thức " + String.join(", ", ac.scope.methods()));
        return f.isEmpty() ? t : t + " (" + String.join("; ", f) + ")";
    }

    /** Bo loc chung: from, to (han nop), region, investor, method, stage, status, owner */
    private List<Bid> filtered(List<Bid> in, Map<String, String> p) {
        LocalDate from = date(p.get("from")), to = date(p.get("to"));
        return in.stream()
                .filter(b -> from == null || (b.getSubmitDeadline() != null && !b.getSubmitDeadline().isBefore(from)))
                .filter(b -> to == null || (b.getSubmitDeadline() != null && !b.getSubmitDeadline().isAfter(to)))
                .filter(b -> blank(p.get("region")) || p.get("region").equals(b.getRegionCode()))
                .filter(b -> blank(p.get("investor")) || p.get("investor").equals(b.getInvestorCode()))
                .filter(b -> blank(p.get("method")) || p.get("method").equals(b.getMethodCode()))
                .filter(b -> blank(p.get("stage")) || p.get("stage").equals(String.valueOf(b.getStage())))
                .filter(b -> blank(p.get("status")) || p.get("status").equals(b.getStatus()))
                .filter(b -> blank(p.get("owner")) || p.get("owner").equals(String.valueOf(b.getOwnerId())))
                .toList();
    }

    // =========================================================== 1. Tong quan lanh dao
    private ReportResult.Builder overview(Ctx ac, List<Bid> bs, boolean money) {
        var r = ReportResult.builder("OVERVIEW", "Tổng quan lãnh đạo").subtitle("Ngày " + LocalDate.now());
        List<Bid> active = bs.stream().filter(Bid::isActive).toList();
        Map<Long, Map<String, Object>> flags = new HashMap<>();
        bs.forEach(b -> flags.put(b.getId(), views.flag(b)));
        long late = active.stream().filter(b -> "late".equals(key(flags.get(b.getId())))).count();
        long soon = active.stream().filter(b -> "soon".equals(key(flags.get(b.getId())))).count();
        int year = LocalDate.now().getYear();
        List<Bid> decided = bs.stream().filter(b -> ("TRUNG".equals(b.getStatus()) || "TRUOT".equals(b.getStatus())) && resultYear(b) == year).toList();
        long won = decided.stream().filter(b -> "TRUNG".equals(b.getStatus())).count();
        r.kpi("Gói đang xử lý", active.size(), "num", null)
                .kpi("Quá hạn", late, "num", "Theo hạn giai đoạn")
                .kpi("Sắp hạn", soon, "num", "Trong " + ref.sla("soonDays", 3) + " ngày")
                .kpi("Trúng thầu " + year, won + "/" + decided.size(), "text", decided.isEmpty() ? null : pct(won, decided.size()) + "% tỷ lệ trúng");
        if (money) r.kpi("Giá trị pipeline", active.stream().filter(b -> "DANG".equals(b.getStatus())).map(Bid::getEstValue).reduce(BigDecimal.ZERO, BigDecimal::add), "money", "Gói đang dự thầu, đồng");

        List<Col> cols = new ArrayList<>(List.of(new Col("stage", "Giai đoạn", "text"), new Col("count", "Số gói", "num"),
                new Col("late", "Quá hạn", "num"), new Col("soon", "Sắp hạn", "num"), new Col("ok", "Đúng hạn", "num")));
        if (money) cols.add(new Col("value", "Giá trị dự kiến (đồng)", "money"));
        List<Map<String, Object>> rows = new ArrayList<>();
        for (int s = 1; s <= 5; s++) {
            int st = s;
            List<Bid> in = active.stream().filter(b -> b.getStage() == st).toList();
            rows.add(Maps.of("stage", "GĐT" + s + " · " + BidView.STAGE_NAMES[s], "count", in.size(),
                    "late", in.stream().filter(b -> "late".equals(key(flags.get(b.getId())))).count(),
                    "soon", in.stream().filter(b -> "soon".equals(key(flags.get(b.getId())))).count(),
                    "ok", in.stream().filter(b -> "ok".equals(key(flags.get(b.getId())))).count(),
                    "value", in.stream().map(Bid::getEstValue).reduce(BigDecimal.ZERO, BigDecimal::add)));
        }
        r.section("Gói đang xử lý theo giai đoạn", cols, rows, sum(rows, cols, "count", "late", "soon", "ok", "value"));

        List<Map<String, Object>> bidRows = bidService.rows(active, ac);
        List<Col> lc = List.of(new Col("code", "Mã gói", "text"), new Col("name", "Tên gói", "text"), new Col("investor", "Chủ đầu tư", "text"),
                new Col("submitDeadline", "Hạn nộp", "date"), new Col("stageLabel", "Trạng thái", "text"), new Col("holder", "Người giữ việc", "text"),
                new Col("flagLabel", "Cờ hạn", "text"));
        int window = 30;
        r.section("Gói sắp đến hạn nộp (" + window + " ngày tới)", lc, bidRows.stream().filter(x -> "DANG".equals(x.get("status")))
                .filter(x -> x.get("submitDeadline") instanceof LocalDate d && !d.isBefore(LocalDate.now()) && !d.isAfter(LocalDate.now().plusDays(window)))
                .sorted(Comparator.comparing(x -> (LocalDate) x.get("submitDeadline"))).map(this::flatRow).toList(), null);
        r.section("Gói quá hạn giai đoạn", lc, bidRows.stream().filter(x -> x.get("flag") instanceof Map<?, ?> f && "late".equals(f.get("key")))
                .map(this::flatRow).toList(), null);
        return r;
    }

    @SuppressWarnings("unchecked")
    private Map<String, Object> flatRow(Map<String, Object> x) {
        Map<String, Object> v = (Map<String, Object>) x.get("view");
        Map<String, Object> f = (Map<String, Object>) x.get("flag");
        Map<String, Object> m = new LinkedHashMap<>(x);
        m.put("stageLabel", "GĐT" + x.get("stage") + " · " + v.get("label"));
        m.put("holder", v.get("holderName"));
        m.put("flagLabel", f == null ? "" : f.get("label"));
        return m;
    }

    // =========================================================== 2. Bao cao luoi chi tiet goi thau
    /** Danh muc cot: key, nhan, kieu, nhom, nhay cam (price | hq | null), mac dinh */
    private record GridCol(String key, String label, String type, String group, String sens, boolean def) {}

    private static final List<GridCol> GRID = List.of(
            new GridCol("code", "Mã gói", "text", "Định danh", null, true),
            new GridCol("name", "Tên gói", "text", "Định danh", null, true),
            new GridCol("investor", "Chủ đầu tư", "text", "Định danh", null, true),
            new GridCol("method", "Hình thức", "text", "Định danh", null, false),
            new GridCol("region", "Vùng nuôi", "text", "Định danh", null, false),
            new GridCol("product", "Cấu hình", "text", "Định danh", null, false),
            new GridCol("quantity", "Số lượng", "num", "Định danh", null, true),
            new GridCol("owner", "Người phụ trách", "text", "Định danh", null, true),
            new GridCol("createdAt", "Ngày tạo", "date", "Định danh", null, false),
            new GridCol("stage", "Giai đoạn", "text", "Trạng thái", null, true),
            new GridCol("sub", "Trạng thái con", "text", "Trạng thái", null, true),
            new GridCol("holder", "Người giữ việc", "text", "Trạng thái", null, false),
            new GridCol("stageDue", "Hạn giai đoạn", "date", "Trạng thái", null, false),
            new GridCol("flag", "Cờ hạn", "text", "Trạng thái", null, true),
            new GridCol("deadline", "Hạn nộp thầu", "date", "Trạng thái", null, true),
            new GridCol("result", "Kết quả", "text", "Trạng thái", null, true),
            new GridCol("reason", "Lý do không trúng / đóng", "text", "Trạng thái", null, false),
            new GridCol("capacity", "Công suất (lồng/ngày)", "num", "Kỹ thuật, sản xuất", null, false),
            new GridCol("prodDays", "Số ngày sản xuất", "num", "Kỹ thuật, sản xuất", null, false),
            new GridCol("trucks", "Số xe", "num", "Kỹ thuật, sản xuất", null, false),
            new GridCol("trips", "Số chuyến", "num", "Kỹ thuật, sản xuất", null, false),
            new GridCol("estValue", "Giá trị dự kiến (đồng)", "money", "Giá và hiệu quả", "price", true),
            new GridCol("bidPrice", "Giá dự thầu (đồng)", "money", "Giá và hiệu quả", "price", true),
            new GridCol("winPrice", "Giá trúng thầu (đồng)", "money", "Giá và hiệu quả", "price", false),
            new GridCol("rivalPrice", "Giá nhà thầu trúng (đồng)", "money", "Giá và hiệu quả", "price", false),
            new GridCol("cost", "Tổng chi phí dự kiến (đồng)", "money", "Giá và hiệu quả", "hq", false),
            new GridCol("profit", "Lợi nhuận dự kiến (đồng)", "money", "Giá và hiệu quả", "hq", false),
            new GridCol("margin", "Biên %", "pct", "Giá và hiệu quả", "hq", true),
            new GridCol("hqLevel", "Mức so ngưỡng", "text", "Giá và hiệu quả", "hq", false),
            new GridCol("apprRound", "Số vòng trình", "num", "Phê duyệt", null, false),
            new GridCol("apprStatus", "Duyệt hiện tại", "text", "Phê duyệt", null, false),
            new GridCol("postStep", "Bước sau thầu", "text", "Sau thầu", null, false),
            new GridCol("planPct", "Tiến độ kế hoạch %", "pct", "Kế hoạch", null, false),
            new GridCol("planLate", "Việc trễ", "num", "Kế hoạch", null, false));

    /** Danh sach cot ma nguoi dung duoc chon (cot nhay cam khong co quyen thi khong lo ten) */
    public List<Map<String, Object>> gridColumns(AuthUser u) {
        boolean price = access.can(u, "gdt3-gia", Level.VIEW), hq = access.can(u, "gdt3-hq", Level.VIEW);
        return GRID.stream().filter(c -> c.sens() == null || ("price".equals(c.sens()) && price) || ("hq".equals(c.sens()) && hq))
                .map(c -> Maps.of("key", c.key(), "label", c.label(), "type", c.type(), "group", c.group(), "default", c.def())).toList();
    }

    private ReportResult.Builder grid(Ctx ac, List<Bid> bs, Map<String, String> p) {
        AuthUser u = ac.user;
        Set<String> allowed = gridColumns(u).stream().map(m -> (String) m.get("key")).collect(Collectors.toCollection(LinkedHashSet::new));
        List<String> wanted = blank(p.get("cols")) ? GRID.stream().filter(GridCol::def).map(GridCol::key).toList() : Arrays.asList(p.get("cols").split(","));
        List<GridCol> cols = wanted.stream().map(String::trim).filter(allowed::contains)
                .map(k -> GRID.stream().filter(c -> c.key().equals(k)).findFirst().orElseThrow()).toList();
        if (cols.isEmpty()) throw ApiException.bad("Chọn ít nhất một cột");
        Set<Long> ids = bs.stream().map(Bid::getId).collect(Collectors.toSet());
        Map<Long, List<BidUnitCard>> cm = cards.findByBidIdIn(ids).stream().collect(Collectors.groupingBy(BidUnitCard::getBidId));
        Map<Long, String> names = plan.names();
        Map<String, String> inv = ref.names("INVESTOR"), met = ref.names("METHOD"), reg = ref.names("REGION"), prod = ref.names("PRODUCT");
        List<Map<String, Object>> rows = new ArrayList<>();
        for (Bid b : bs) {
            boolean price = ac.area(b, "gdt3-gia").atLeast(Level.VIEW), hq = ac.area(b, "gdt3-hq").atLeast(Level.VIEW);
            List<BidApproval> aps = approvals.findByBidIdOrderByRoundAscLevelAsc(b.getId());
            List<BidUnitCard> cs = cm.getOrDefault(b.getId(), List.of());
            BidView.View v = views.view(b, cs, aps.stream().filter(a -> "PENDING".equals(a.getStatus())).toList(), names);
            Map<String, Object> fl = views.flag(b);
            Map<String, Object> row = new LinkedHashMap<>();
            BidPrice pr = price || hq ? prices.findById(b.getId()).orElse(null) : null;
            for (GridCol c : cols) {
                Object val = switch (c.key()) {
                    case "code" -> b.getCode();
                    case "name" -> b.getName();
                    case "investor" -> inv.getOrDefault(b.getInvestorCode(), b.getInvestorCode());
                    case "method" -> met.getOrDefault(b.getMethodCode(), b.getMethodCode());
                    case "region" -> reg.getOrDefault(b.getRegionCode(), b.getRegionCode());
                    case "product" -> prod.getOrDefault(b.getProductCode(), b.getProductCode());
                    case "quantity" -> b.getQuantity();
                    case "owner" -> names.get(b.getOwnerId());
                    case "createdAt" -> b.getCreatedAt().toLocalDate();
                    case "stage" -> "GĐT" + b.getStage() + " · " + BidView.STAGE_NAMES[b.getStage()];
                    case "sub" -> v.label();
                    case "holder" -> v.holderName();
                    case "stageDue" -> b.getStageDue();
                    case "flag" -> fl == null ? null : fl.get("short");
                    case "deadline" -> b.getSubmitDeadline();
                    case "result" -> BidView.resultLabel(b);
                    case "reason" -> b.getReason();
                    case "capacity" -> cardVal(cs, "nm", "capacityPerDay");
                    case "prodDays" -> cardVal(cs, "nm", "productionDays");
                    case "trucks" -> cardVal(cs, "vt", "trucks");
                    case "trips" -> cardVal(cs, "vt", "trips");
                    case "estValue" -> price ? b.getEstValue() : null;
                    case "bidPrice" -> price && pr != null && pr.isLocked() ? pr.getTotal() : null;
                    case "winPrice" -> price && b.getResult() != null ? Maps.dec(b.getResult().get("winPrice")) : null;
                    case "rivalPrice" -> price && b.getAnalysis() != null ? Maps.dec(b.getAnalysis().get("rivalPrice")) : null;
                    case "cost", "profit", "margin", "hqLevel" -> hq ? hqVal(b, pr, c.key()) : null;
                    case "apprRound" -> aps.stream().mapToInt(BidApproval::getRound).max().orElse(0);
                    case "apprStatus" -> aps.stream().filter(a -> "PENDING".equals(a.getStatus())).findFirst().map(a -> "Chờ cấp " + a.getLevel()).orElse(null);
                    case "postStep" -> "TRUNG".equals(b.getStatus()) ? v.label() : null;
                    case "planPct", "planLate" -> {
                        @SuppressWarnings("unchecked") Map<String, Object> s = (Map<String, Object>) plan.planOf(b).get("summary");
                        yield "planPct".equals(c.key()) ? s.get("percent") : s.get("late");
                    }
                    default -> null;
                };
                row.put(c.key(), val);
            }
            rows.add(row);
        }
        String sortKey = p.getOrDefault("sort", "code");
        rows.sort(Comparator.comparing((Map<String, Object> m) -> String.valueOf(m.getOrDefault(sortKey, ""))));
        List<Col> out = cols.stream().map(c -> new Col(c.key(), c.label(), c.type())).toList();
        Map<String, Object> totals = new LinkedHashMap<>();
        for (GridCol c : cols) {
            if ("money".equals(c.type()) || List.of("quantity", "trucks", "trips").contains(c.key())) {
                BigDecimal t = rows.stream().map(m -> Maps.dec(m.get(c.key()))).filter(Objects::nonNull).reduce(BigDecimal.ZERO, BigDecimal::add);
                totals.put(c.key(), t);
            }
        }
        if (!totals.isEmpty()) totals.put(cols.get(0).key(), rows.size() + " gói");
        var r = ReportResult.builder("BID_GRID", "Chi tiết gói thầu").subtitle(rows.size() + " gói");
        r.section(null, out, rows, totals);
        return r;
    }

    private static Object cardVal(List<BidUnitCard> cs, String unit, String key) {
        return cs.stream().filter(c -> unit.equals(c.getUnit()) && c.getResult() != null).map(c -> Maps.dec(c.getResult().get(key))).filter(Objects::nonNull).findFirst().orElse(null);
    }

    private Object hqVal(Bid b, BidPrice pr, String key) {
        BidCost c = costs.findById(b.getId()).orElse(null);
        if (c == null || c.getRows() == null || c.getRows().isEmpty()) return null;
        HqCalc.Result r = HqCalc.calc(pr != null ? pr.getTotal() : b.getEstValue(), c.getRows(), ref.hqMin(), ref.hqBuf());
        return switch (key) {
            case "cost" -> r.totalCost();
            case "profit" -> r.profit();
            case "margin" -> r.margin();
            default -> r.levelLabel();
        };
    }

    // =========================================================== 3. Ty le trung thau
    private ReportResult.Builder winRate(List<Bid> bs, boolean money, Map<String, String> p) {
        int year = blank(p.get("year")) ? LocalDate.now().getYear() : Integer.parseInt(p.get("year"));
        List<Bid> d = bs.stream().filter(b -> ("TRUNG".equals(b.getStatus()) || "TRUOT".equals(b.getStatus())) && resultYear(b) == year).toList();
        long won = d.stream().filter(b -> "TRUNG".equals(b.getStatus())).count();
        var r = ReportResult.builder("WIN_RATE", "Tỷ lệ trúng thầu").subtitle("Năm " + year);
        r.kpi("Gói có kết quả", d.size(), "num", null).kpi("Trúng", won, "num", null).kpi("Không trúng", d.size() - won, "num", null)
                .kpi("Tỷ lệ trúng", d.isEmpty() ? 0 : pct(won, d.size()), "pct", null);
        if (money) r.kpi("Giá trị trúng", d.stream().filter(b -> "TRUNG".equals(b.getStatus())).map(this::wonValue).reduce(BigDecimal.ZERO, BigDecimal::add), "money", "đồng");
        r.section("Theo tháng có kết quả", winCols("Tháng", money), group(d, b -> String.format("%02d/%d", resultMonth(b), year), money), null);
        Map<String, String> inv = ref.names("INVESTOR"), met = ref.names("METHOD");
        r.section("Theo chủ đầu tư", winCols("Chủ đầu tư", money), group(d, b -> inv.getOrDefault(b.getInvestorCode(), "—"), money), null);
        r.section("Theo hình thức lựa chọn nhà thầu", winCols("Hình thức", money), group(d, b -> met.getOrDefault(b.getMethodCode(), "—"), money), null);
        Map<String, Long> reasons = d.stream().filter(b -> "TRUOT".equals(b.getStatus()))
                .collect(Collectors.groupingBy(b -> Optional.ofNullable(b.getReason()).orElse("Chưa phân tích"), TreeMap::new, Collectors.counting()));
        r.section("Lý do không trúng", List.of(new Col("reason", "Lý do", "text"), new Col("count", "Số gói", "num")),
                reasons.entrySet().stream().map(e -> Maps.of("reason", e.getKey(), "count", e.getValue())).toList(), null);
        return r;
    }

    private BigDecimal wonValue(Bid b) {
        BigDecimal w = b.getResult() == null ? null : Maps.dec(b.getResult().get("winPrice"));
        return w != null ? w : b.getEstValue();
    }

    private static List<Col> winCols(String dim, boolean money) {
        List<Col> c = new ArrayList<>(List.of(new Col("dim", dim, "text"), new Col("total", "Có kết quả", "num"), new Col("won", "Trúng", "num"),
                new Col("lost", "Không trúng", "num"), new Col("rate", "Tỷ lệ trúng", "pct")));
        if (money) c.add(new Col("value", "Giá trị trúng (đồng)", "money"));
        return c;
    }

    private List<Map<String, Object>> group(List<Bid> d, Function<Bid, String> key, boolean money) {
        Map<String, List<Bid>> g = d.stream().collect(Collectors.groupingBy(key, TreeMap::new, Collectors.toList()));
        return g.entrySet().stream().map(e -> {
            long w = e.getValue().stream().filter(b -> "TRUNG".equals(b.getStatus())).count();
            return Maps.of("dim", e.getKey(), "total", e.getValue().size(), "won", w, "lost", e.getValue().size() - w, "rate", pct(w, e.getValue().size()),
                    "value", money ? e.getValue().stream().filter(b -> "TRUNG".equals(b.getStatus())).map(this::wonValue).reduce(BigDecimal.ZERO, BigDecimal::add) : null);
        }).toList();
    }

    private static int resultYear(Bid b) {
        String d = b.getResult() == null ? null : (String) b.getResult().get("resultDate");
        return d != null ? LocalDate.parse(d).getYear() : b.getUpdatedAt().getYear();
    }

    private static int resultMonth(Bid b) {
        String d = b.getResult() == null ? null : (String) b.getResult().get("resultDate");
        return d != null ? LocalDate.parse(d).getMonthValue() : b.getUpdatedAt().getMonthValue();
    }

    // =========================================================== 4. Thoi gian xu ly theo giai doan
    private ReportResult.Builder stageTime(List<Bid> bs) {
        Set<Long> ids = bs.stream().map(Bid::getId).collect(Collectors.toSet());
        Map<Integer, List<Double>> dur = new TreeMap<>();
        for (Long id : ids) {
            for (BidStageLog l : stageLogs.findByBidIdOrderByEnteredAtAsc(id)) {
                if (l.getLeftAt() == null || l.getStage() > 4) continue;
                dur.computeIfAbsent(l.getStage(), k -> new ArrayList<>()).add(Duration.between(l.getEnteredAt(), l.getLeftAt()).toHours() / 24.0);
            }
        }
        var r = ReportResult.builder("STAGE_TIME", "Thời gian xử lý theo giai đoạn").subtitle("Các lượt giai đoạn đã hoàn tất");
        List<Map<String, Object>> rows = new ArrayList<>();
        for (int s = 1; s <= 4; s++) {
            List<Double> l = dur.getOrDefault(s, List.of());
            double avg = l.stream().mapToDouble(x -> x).average().orElse(0);
            int target = ref.sla("gdt" + s, 0);
            final int st = s;
            long open = bs.stream().filter(b -> b.isActive() && b.getStage() == st).count();
            rows.add(Maps.of("stage", "GĐT" + s + " · " + BidView.STAGE_NAMES[s], "count", l.size(), "avg", round1(avg),
                    "target", target, "status", l.isEmpty() ? "Chưa có dữ liệu" : avg <= target ? "Đạt" : "Vượt hạn chuẩn", "open", open));
        }
        r.section("Trung bình số ngày mỗi giai đoạn", List.of(new Col("stage", "Giai đoạn", "text"), new Col("count", "Lượt đã xong", "num"),
                new Col("avg", "TB số ngày", "num"), new Col("target", "Hạn chuẩn (ngày)", "num"), new Col("status", "Đánh giá", "text"),
                new Col("open", "Đang ở giai đoạn", "num")), rows, null);
        // theo don vi GĐT2
        List<Map<String, Object>> units = new ArrayList<>();
        List<BidUnitCard> cs = cards.findByBidIdIn(ids);
        for (String u : BidView.UNITS) {
            List<BidUnitCard> l = cs.stream().filter(c -> u.equals(c.getUnit()) && c.getRequestedAt() != null && c.getSentAt() != null).toList();
            double avg = l.stream().mapToDouble(c -> Duration.between(c.getRequestedAt(), c.getSentAt()).toHours() / 24.0).average().orElse(0);
            long late = l.stream().filter(c -> c.getDueDate() != null && c.getSentAt().toLocalDate().isAfter(c.getDueDate())).count();
            long open = cs.stream().filter(c -> u.equals(c.getUnit()) && "DANG".equals(c.getStatus())).count();
            units.add(Maps.of("unit", BidView.UNIT_NAME.get(u), "handled", l.size(), "avg", round1(avg), "lateRate", l.isEmpty() ? 0 : pct(late, l.size()), "open", open));
        }
        r.section("Đơn vị bóc tách GĐT2", List.of(new Col("unit", "Đơn vị", "text"), new Col("handled", "Đã gửi kết quả", "num"),
                new Col("avg", "TB ngày xử lý", "num"), new Col("lateRate", "Tỷ lệ trễ", "pct"), new Col("open", "Đang làm", "num")), units, null);
        return r;
    }

    // =========================================================== 5. Thoi gian phe duyet
    private ReportResult.Builder approvalTime(List<Bid> bs) {
        Set<Long> ids = bs.stream().map(Bid::getId).collect(Collectors.toSet());
        List<BidApproval> all = ids.isEmpty() ? List.of() : ids.stream().flatMap(id -> approvals.findByBidIdOrderByRoundAscLevelAsc(id).stream()).toList();
        var r = ReportResult.builder("APPROVAL_TIME", "Thời gian phê duyệt");
        List<Map<String, Object>> rows = new ArrayList<>();
        for (int lv = 2; lv <= 4; lv++) {
            int L = lv;
            List<BidApproval> l = all.stream().filter(a -> a.getLevel() == L).toList();
            List<BidApproval> acted = l.stream().filter(a -> a.getActedAt() != null && a.getActivatedAt() != null).toList();
            double avg = acted.stream().mapToDouble(a -> Duration.between(a.getActivatedAt(), a.getActedAt()).toHours() / 24.0).average().orElse(0);
            List<BidApproval> pend = l.stream().filter(a -> "PENDING".equals(a.getStatus())).toList();
            long oldest = pend.stream().filter(a -> a.getActivatedAt() != null).mapToLong(a -> ChronoUnit.DAYS.between(a.getActivatedAt().toLocalDate(), LocalDate.now())).max().orElse(0);
            rows.add(Maps.of("level", "Cấp " + lv, "who", BidView.roleLabel(Map.of(2, "tb", 3, "gd", 4, "ct").get(lv)),
                    "approved", l.stream().filter(a -> "APPROVED".equals(a.getStatus())).count(),
                    "returned", l.stream().filter(a -> "RETURNED".equals(a.getStatus())).count(),
                    "avg", round1(avg), "pending", pend.size(), "oldest", oldest));
        }
        r.kpi("Đang chờ duyệt", all.stream().filter(a -> "PENDING".equals(a.getStatus())).count(), "num", null)
                .kpi("Bị trả lại", all.stream().filter(a -> "RETURNED".equals(a.getStatus())).count(), "num", "Tổng các vòng");
        r.section("Theo cấp duyệt", List.of(new Col("level", "Cấp", "text"), new Col("who", "Người duyệt", "text"), new Col("approved", "Đã duyệt", "num"),
                new Col("returned", "Trả lại", "num"), new Col("avg", "TB ngày xử lý", "num"), new Col("pending", "Đang chờ", "num"),
                new Col("oldest", "Chờ lâu nhất (ngày)", "num")), rows, null);
        return r;
    }

    // =========================================================== 6. Khoi luong viec theo nguoi
    private ReportResult.Builder workload(List<Bid> bs) {
        Set<Long> ids = bs.stream().filter(Bid::isActive).map(Bid::getId).collect(Collectors.toSet());
        Map<Long, User> users = ref.userMap();
        List<BidTask> open = tasks.findByStatusIn(List.of("TODO", "DOING", "BLOCKED")).stream().filter(t -> ids.contains(t.getBidId())).toList();
        Map<Long, List<BidTask>> by = open.stream().filter(t -> t.getAssigneeId() != null).collect(Collectors.groupingBy(BidTask::getAssigneeId));
        LocalDate today = LocalDate.now();
        List<Map<String, Object>> rows = by.entrySet().stream().map(e -> {
            User u = users.get(e.getKey());
            List<BidTask> l = e.getValue();
            return Maps.of("person", u == null ? "?" : u.getFullName(), "dept", u == null ? null : ref.deptName(u.getDepartmentId()),
                    "role", u == null ? null : BidView.roleLabel(ref.roleCodeOf(u.getId())), "open", l.size(),
                    "late", l.stream().filter(t -> t.getDueDate() != null && t.getDueDate().isBefore(today)).count(),
                    "week", l.stream().filter(t -> t.getDueDate() != null && !t.getDueDate().isBefore(today) && !t.getDueDate().isAfter(today.plusDays(7))).count(),
                    "blocked", l.stream().filter(t -> "BLOCKED".equals(t.getStatus())).count(),
                    "bids", l.stream().map(BidTask::getBidId).distinct().count());
        }).sorted(Comparator.comparing((Map<String, Object> m) -> -((Number) m.get("open")).longValue())).collect(Collectors.toList());
        List<Col> cols = List.of(new Col("person", "Người", "text"), new Col("dept", "Đơn vị", "text"), new Col("role", "Vai", "text"),
                new Col("bids", "Số gói", "num"), new Col("open", "Việc đang mở", "num"), new Col("late", "Trễ hạn", "num"),
                new Col("week", "Đến hạn 7 ngày", "num"), new Col("blocked", "Bị chặn", "num"));
        var r = ReportResult.builder("WORKLOAD", "Khối lượng việc theo người");
        r.kpi("Việc đang mở", open.size(), "num", null).kpi("Trễ hạn", open.stream().filter(t -> t.getDueDate() != null && t.getDueDate().isBefore(today)).count(), "num", null)
                .kpi("Bị chặn", open.stream().filter(t -> "BLOCKED".equals(t.getStatus())).count(), "num", null);
        r.section("Theo người", cols, rows, sum(rows, cols, "open", "late", "week", "blocked"));
        Map<String, List<Map<String, Object>>> byDept = rows.stream().collect(Collectors.groupingBy(m -> String.valueOf(m.get("dept")), TreeMap::new, Collectors.toList()));
        List<Map<String, Object>> dr = byDept.entrySet().stream().map(e -> Maps.of("dept", e.getKey(),
                "open", e.getValue().stream().mapToLong(m -> ((Number) m.get("open")).longValue()).sum(),
                "late", e.getValue().stream().mapToLong(m -> ((Number) m.get("late")).longValue()).sum(),
                "blocked", e.getValue().stream().mapToLong(m -> ((Number) m.get("blocked")).longValue()).sum())).toList();
        r.section("Theo đơn vị", List.of(new Col("dept", "Đơn vị", "text"), new Col("open", "Việc đang mở", "num"), new Col("late", "Trễ hạn", "num"),
                new Col("blocked", "Bị chặn", "num")), dr, null);
        return r;
    }

    // =========================================================== 7. Tai san xuat
    private ReportResult.Builder production(List<Bid> bs) {
        List<Bid> won = bs.stream().filter(b -> "TRUNG".equals(b.getStatus()) && !"g5-xong".equals(b.getSubStatus())).toList();
        Map<String, String> prod = ref.names("PRODUCT");
        List<Map<String, Object>> rows = new ArrayList<>();
        for (Bid b : won) {
            Map<String, Object> plan55 = posts.findByBidIdAndStepCode(b.getId(), "5.5").map(BidPostStep::getData).orElse(null);
            LocalDate start = plan55 == null ? null : date((String) plan55.get("productionStart"));
            LocalDate end = plan55 == null ? null : date((String) plan55.get("productionEnd"));
            BigDecimal cap = (BigDecimal) cardVal(cards.findByBidId(b.getId()), "nm", "capacityPerDay");
            rows.add(Maps.of("code", b.getCode(), "name", b.getName(), "product", prod.getOrDefault(b.getProductCode(), b.getProductCode()),
                    "qty", b.getQuantity(), "capacity", cap, "start", start, "end", end,
                    "month", start != null ? String.format("%02d/%d", start.getMonthValue(), start.getYear()) : "Chưa lập lịch",
                    "step", views.view(b, List.of(), List.of(), Map.of()).label()));
        }
        var r = ReportResult.builder("PRODUCTION_LOAD", "Tải sản xuất");
        r.kpi("Gói đang sản xuất / chờ", won.size(), "num", null).kpi("Tổng số lượng", won.stream().mapToInt(b -> Optional.ofNullable(b.getQuantity()).orElse(0)).sum(), "num", "lồng / đoạn / module");
        Map<String, List<Map<String, Object>>> byMonth = rows.stream().collect(Collectors.groupingBy(m -> (String) m.get("month"), TreeMap::new, Collectors.toList()));
        r.section("Theo tháng bắt đầu sản xuất", List.of(new Col("month", "Tháng", "text"), new Col("bids", "Số gói", "num"), new Col("qty", "Số lượng", "num")),
                byMonth.entrySet().stream().map(e -> Maps.of("month", e.getKey(), "bids", e.getValue().size(),
                        "qty", e.getValue().stream().mapToInt(m -> m.get("qty") == null ? 0 : ((Number) m.get("qty")).intValue()).sum())).toList(), null);
        r.section("Chi tiết gói", List.of(new Col("code", "Mã gói", "text"), new Col("name", "Tên gói", "text"), new Col("product", "Cấu hình", "text"),
                new Col("qty", "Số lượng", "num"), new Col("capacity", "Công suất/ngày", "num"), new Col("start", "Bắt đầu", "date"),
                new Col("end", "Kết thúc", "date"), new Col("step", "Bước hiện tại", "text")), rows, null);
        return r;
    }

    // =========================================================== 8. Mua hang PR
    private ReportResult.Builder prStatus(Ctx ac, List<Bid> bs) {
        Map<Long, Bid> bm = bs.stream().collect(Collectors.toMap(Bid::getId, b -> b));
        List<PurchaseRequest> list = prs.findAllByOrderByCreatedAtDesc().stream().filter(p -> p.getBidId() == null || bm.containsKey(p.getBidId())).toList();
        boolean price = access.can(ac.user, "pr-price", Level.VIEW);
        Map<Long, List<PrLine>> lines = prLines.findByPrIdIn(list.stream().map(PurchaseRequest::getId).toList()).stream().collect(Collectors.groupingBy(PrLine::getPrId));
        var r = ReportResult.builder("PR_STATUS", "Tình trạng Mua hàng PR");
        Map<String, List<PurchaseRequest>> by = list.stream().collect(Collectors.groupingBy(PurchaseRequest::getStatus));
        List<Col> sc = new ArrayList<>(List.of(new Col("status", "Trạng thái", "text"), new Col("count", "Số PR", "num"), new Col("lines", "Số dòng", "num")));
        if (price) sc.add(new Col("value", "Giá trị (đồng)", "money"));
        List<Map<String, Object>> rows = PrController.STATUS.entrySet().stream().sorted(Map.Entry.comparingByKey()).map(e -> {
            List<PurchaseRequest> l = by.getOrDefault(e.getKey(), List.of());
            return Maps.of("status", e.getValue(), "count", l.size(), "lines", l.stream().mapToInt(x -> lines.getOrDefault(x.getId(), List.of()).size()).sum(),
                    "value", price ? l.stream().flatMap(x -> lines.getOrDefault(x.getId(), List.of()).stream())
                            .map(x -> x.getUnitPrice() == null ? BigDecimal.ZERO : x.getUnitPrice().multiply(x.getQuantity())).reduce(BigDecimal.ZERO, BigDecimal::add) : null);
        }).toList();
        r.kpi("Tổng PR", list.size(), "num", null).kpi("Lỗi / bị từ chối", by.getOrDefault("LOI", List.of()).size() + by.getOrDefault("TU_CHOI", List.of()).size(), "num", "Cần xử lý");
        r.section("Theo trạng thái", sc, rows, sum(rows, sc, "count", "lines", "value"));
        r.section("PR cần xử lý (lỗi gửi, bị từ chối, nháp)", List.of(new Col("code", "Mã PR", "text"), new Col("bid", "Gói", "text"), new Col("name", "Tên", "text"),
                new Col("status", "Trạng thái", "text"), new Col("needBy", "Ngày cần hàng", "date"), new Col("error", "Thông báo lỗi", "text")),
                list.stream().filter(x -> Set.of("LOI", "TU_CHOI", "NHAP").contains(x.getStatus())).map(x -> Maps.of("code", x.getCode(),
                        "bid", x.getBidId() == null ? null : bm.get(x.getBidId()).getCode(), "name", x.getName(), "status", PrController.STATUS.get(x.getStatus()),
                        "needBy", x.getNeedBy(), "error", x.getErrorMsg())).toList(), null);
        if (!price) r.note("Đơn giá, giá trị PR được ẩn theo quyền.");
        return r;
    }

    // =========================================================== 9. Ho so nang luc sap het han
    private ReportResult.Builder capability(Map<String, String> p) {
        int days = blank(p.get("days")) ? 60 : Integer.parseInt(p.get("days"));
        Map<String, String> cats = ref.names("CAP_CATEGORY");
        LocalDate lim = LocalDate.now().plusDays(days);
        List<Map<String, Object>> rows = docs.findAllByOrderByCategoryAscCodeAsc().stream().filter(d -> d.getExpiryDate() != null && !d.getExpiryDate().isAfter(lim))
                .sorted(Comparator.comparing(d -> d.getExpiryDate()))
                .map(d -> Maps.of("code", d.getCode(), "name", d.getName(), "category", cats.getOrDefault(d.getCategory(), d.getCategory()), "issuer", d.getIssuer(),
                        "expiry", d.getExpiryDate(), "state", LibraryController.expiry(d.getExpiryDate()).get("label"))).toList();
        var r = ReportResult.builder("CAPABILITY_EXPIRY", "Hồ sơ năng lực sắp hết hạn").subtitle("Trong " + days + " ngày tới và đã hết hạn");
        r.kpi("Đã hết hạn", rows.stream().filter(m -> String.valueOf(m.get("state")).startsWith("Đã")).count(), "num", null)
                .kpi("Sắp hết hạn", rows.stream().filter(m -> !String.valueOf(m.get("state")).startsWith("Đã")).count(), "num", "Trong " + days + " ngày");
        r.section(null, List.of(new Col("code", "Mã", "text"), new Col("name", "Tên hồ sơ", "text"), new Col("category", "Nhóm", "text"),
                new Col("issuer", "Nơi cấp", "text"), new Col("expiry", "Ngày hết hạn", "date"), new Col("state", "Tình trạng", "text")), rows, null);
        return r;
    }

    // =========================================================== 10. Hoat dong du thau theo thang
    private ReportResult.Builder monthly(List<Bid> bs, boolean money, Map<String, String> p) {
        int year = blank(p.get("year")) ? LocalDate.now().getYear() : Integer.parseInt(p.get("year"));
        var r = ReportResult.builder("MONTHLY_ACTIVITY", "Hoạt động dự thầu theo tháng").subtitle("Năm " + year);
        List<Col> cols = new ArrayList<>(List.of(new Col("month", "Tháng", "text"), new Col("created", "Gói mới tiếp nhận", "num"),
                new Col("submitted", "Đã duyệt và nộp", "num"), new Col("won", "Trúng", "num"), new Col("lost", "Không trúng", "num"),
                new Col("closed", "Đóng / không dự", "num"), new Col("rate", "Tỷ lệ trúng", "pct")));
        if (money) cols.add(new Col("value", "Giá trị trúng (đồng)", "money"));
        Map<Long, Bid> byId = bs.stream().collect(Collectors.toMap(Bid::getId, b -> b));
        Map<Integer, Long> submitted = new HashMap<>();
        for (Bid b : bs) {
            for (BidStageLog l : stageLogs.findByBidIdOrderByEnteredAtAsc(b.getId())) {
                if (l.getStage() == 4 && l.getLeftAt() != null && l.getLeftAt().getYear() == year && byId.containsKey(l.getBidId()))
                    submitted.merge(l.getLeftAt().getMonthValue(), 1L, Long::sum);
            }
        }
        List<Map<String, Object>> rows = new ArrayList<>();
        for (int m = 1; m <= 12; m++) {
            int M = m;
            long created = bs.stream().filter(b -> b.getCreatedAt().getYear() == year && b.getCreatedAt().getMonthValue() == M).count();
            List<Bid> dec = bs.stream().filter(b -> Set.of("TRUNG", "TRUOT").contains(b.getStatus()) && resultYear(b) == year && resultMonth(b) == M).toList();
            long won = dec.stream().filter(b -> "TRUNG".equals(b.getStatus())).count();
            long closed = bs.stream().filter(b -> "DONG".equals(b.getStatus()) && b.getUpdatedAt().getYear() == year && b.getUpdatedAt().getMonthValue() == M).count();
            rows.add(Maps.of("month", String.format("%02d/%d", m, year), "created", created, "submitted", submitted.getOrDefault(m, 0L),
                    "won", won, "lost", dec.size() - won, "closed", closed, "rate", dec.isEmpty() ? null : pct(won, dec.size()),
                    "value", money ? dec.stream().filter(b -> "TRUNG".equals(b.getStatus())).map(this::wonValue).reduce(BigDecimal.ZERO, BigDecimal::add) : null));
        }
        Map<String, Object> tot = sum(rows, cols, "created", "submitted", "won", "lost", "closed", "value");
        long tw = ((BigDecimal) tot.get("won")).longValue(), tl = ((BigDecimal) tot.get("lost")).longValue();
        tot.put("rate", tw + tl == 0 ? null : pct(tw, tw + tl));
        r.kpi("Gói mới tiếp nhận", tot.get("created"), "num", null).kpi("Đã duyệt và nộp", tot.get("submitted"), "num", null)
                .kpi("Trúng / có kết quả", tw + "/" + (tw + tl), "text", tw + tl == 0 ? null : pct(tw, tw + tl) + "% tỷ lệ trúng");
        if (money) r.kpi("Giá trị trúng", tot.get("value"), "money", "đồng");
        r.section("Theo tháng", cols, rows, tot);
        r.note("Gói mới tính theo ngày tạo; đã nộp tính theo ngày rời GĐT4; trúng / không trúng theo ngày có kết quả.");
        return r;
    }

    // =========================================================== 11. Tong hop theo 1 chieu (chu dau tu ...)
    private ReportResult.Builder byDimension(String code, String title, String dimLabel, List<Bid> bs, boolean money, Function<Bid, String> key) {
        var r = ReportResult.builder(code, title).subtitle(bs.size() + " gói trong phạm vi");
        r.section(null, dimCols(dimLabel, money), dimRows(bs, money, key), null);
        return r;
    }

    private static List<Col> dimCols(String dimLabel, boolean money) {
        List<Col> cols = new ArrayList<>(List.of(new Col("dim", dimLabel, "text"), new Col("total", "Tổng số gói", "num"),
                new Col("active", "Đang xử lý", "num"), new Col("won", "Trúng", "num"), new Col("lost", "Không trúng", "num"),
                new Col("closed", "Đã đóng", "num"), new Col("rate", "Tỷ lệ trúng", "pct"), new Col("qty", "Số lượng (lồng)", "num")));
        if (money) {
            cols.add(new Col("pipeline", "Giá trị đang dự thầu (đồng)", "money"));
            cols.add(new Col("value", "Giá trị trúng (đồng)", "money"));
        }
        return cols;
    }

    private List<Map<String, Object>> dimRows(List<Bid> bs, boolean money, Function<Bid, String> key) {
        Map<String, List<Bid>> g = bs.stream().collect(Collectors.groupingBy(key, TreeMap::new, Collectors.toList()));
        List<Map<String, Object>> rows = new ArrayList<>(g.entrySet().stream().map(e -> {
            List<Bid> l = e.getValue();
            long won = l.stream().filter(b -> "TRUNG".equals(b.getStatus())).count();
            long lost = l.stream().filter(b -> "TRUOT".equals(b.getStatus())).count();
            return Maps.of("dim", e.getKey(), "total", l.size(), "active", l.stream().filter(b -> "DANG".equals(b.getStatus())).count(),
                    "won", won, "lost", lost, "closed", l.stream().filter(b -> "DONG".equals(b.getStatus())).count(),
                    "rate", won + lost == 0 ? null : pct(won, won + lost),
                    "qty", l.stream().mapToInt(b -> Optional.ofNullable(b.getQuantity()).orElse(0)).sum(),
                    "pipeline", money ? l.stream().filter(b -> "DANG".equals(b.getStatus())).map(Bid::getEstValue).filter(Objects::nonNull).reduce(BigDecimal.ZERO, BigDecimal::add) : null,
                    "value", money ? l.stream().filter(b -> "TRUNG".equals(b.getStatus())).map(this::wonValue).filter(Objects::nonNull).reduce(BigDecimal.ZERO, BigDecimal::add) : null);
        }).toList());
        rows.sort(Comparator.comparing((Map<String, Object> m) -> -((Number) m.get("total")).longValue()));
        Map<String, Object> t = sum(rows, dimCols("", money), "total", "active", "won", "lost", "closed", "qty", "pipeline", "value");
        t.put("dim", "Tổng");
        long w = ((BigDecimal) t.get("won")).longValue(), lo = ((BigDecimal) t.get("lost")).longValue();
        t.put("rate", w + lo == 0 ? null : pct(w, w + lo));
        rows.add(t);
        return rows;
    }

    // =========================================================== 12. Theo vung nuoi va cau hinh
    private ReportResult.Builder regionProduct(List<Bid> bs, boolean money) {
        Map<String, String> reg = ref.names("REGION"), prod = ref.names("PRODUCT");
        var r = ReportResult.builder("REGION_PRODUCT", "Tổng hợp theo vùng nuôi và cấu hình").subtitle(bs.size() + " gói trong phạm vi");
        r.section("Theo vùng nuôi", dimCols("Vùng nuôi", money), dimRows(bs, money, b -> reg.getOrDefault(b.getRegionCode(), Optional.ofNullable(b.getRegionCode()).orElse("—"))), null);
        r.section("Theo cấu hình sản phẩm", dimCols("Cấu hình", money), dimRows(bs, money, b -> prod.getOrDefault(b.getProductCode(), Optional.ofNullable(b.getProductCode()).orElse("—"))), null);
        return r;
    }

    // =========================================================== 13. Lich han nop thau
    private ReportResult.Builder deadlines(Ctx ac, List<Bid> bs, Map<String, String> p) {
        int days = blank(p.get("days")) ? 60 : Integer.parseInt(p.get("days"));
        LocalDate today = LocalDate.now(), lim = today.plusDays(days);
        List<Map<String, Object>> rows = bidService.rows(bs.stream().filter(b -> "DANG".equals(b.getStatus()) && b.getSubmitDeadline() != null).toList(), ac)
                .stream().map(this::flatRow).toList();
        List<Col> cols = List.of(new Col("code", "Mã gói", "text"), new Col("name", "Tên gói", "text"), new Col("investor", "Chủ đầu tư", "text"),
                new Col("submitDeadline", "Hạn nộp", "date"), new Col("daysLeft", "Còn (ngày)", "num"), new Col("stageLabel", "Trạng thái", "text"),
                new Col("holder", "Người giữ việc", "text"), new Col("flagLabel", "Cờ hạn", "text"));
        Function<Map<String, Object>, LocalDate> dl = m -> (LocalDate) m.get("submitDeadline");
        List<Map<String, Object>> withDays = rows.stream().map(m -> {
            Map<String, Object> x = new LinkedHashMap<>(m);
            x.put("daysLeft", ChronoUnit.DAYS.between(today, dl.apply(m)));
            return x;
        }).sorted(Comparator.comparing(dl)).toList();
        List<Map<String, Object>> overdue = withDays.stream().filter(m -> dl.apply(m).isBefore(today)).toList();
        List<Map<String, Object>> upcoming = withDays.stream().filter(m -> !dl.apply(m).isBefore(today) && !dl.apply(m).isAfter(lim)).toList();
        var r = ReportResult.builder("DEADLINE_SCHEDULE", "Lịch hạn nộp thầu").subtitle("Từ " + today + " đến " + lim);
        r.kpi("Trong 7 ngày", upcoming.stream().filter(m -> !dl.apply(m).isAfter(today.plusDays(7))).count(), "num", null)
                .kpi("Trong " + days + " ngày", upcoming.size(), "num", null)
                .kpi("Đã quá hạn nộp", overdue.size(), "num", "Gói vẫn đang xử lý");
        // nhom theo tuan (thu hai dau tuan)
        Map<LocalDate, List<Map<String, Object>>> weeks = upcoming.stream().collect(Collectors.groupingBy(
                m -> dl.apply(m).minusDays(dl.apply(m).getDayOfWeek().getValue() - 1), TreeMap::new, Collectors.toList()));
        weeks.forEach((mon, l) -> r.section("Tuần " + mon.format(java.time.format.DateTimeFormatter.ofPattern("dd/MM")) + " – "
                + mon.plusDays(6).format(java.time.format.DateTimeFormatter.ofPattern("dd/MM/yyyy")) + " (" + l.size() + " gói)", cols, l, null));
        if (weeks.isEmpty()) r.section("Không có gói nào đến hạn nộp trong " + days + " ngày tới", cols, List.of(), null);
        if (!overdue.isEmpty()) r.section("Đã quá hạn nộp nhưng chưa có kết quả", cols, overdue, null);
        return r;
    }

    // =========================================================== Dashboard
    /** So lieu cho man Tong quan (dashboard): theo vung du lieu va quyen tien cua nguoi xem */
    public Map<String, Object> dashboard(AuthUser u) {
        Ctx ac = access.ctx(u);
        List<Bid> bs = bids.findAll().stream().filter(ac::sees).toList();
        boolean money = access.can(u, "gdt3-gia", Level.VIEW);
        LocalDate today = LocalDate.now();
        int year = today.getYear();
        List<Bid> active = bs.stream().filter(b -> "DANG".equals(b.getStatus())).toList();
        Map<Long, Map<String, Object>> flags = new HashMap<>();
        active.forEach(b -> flags.put(b.getId(), views.flag(b)));
        List<Bid> decided = bs.stream().filter(b -> Set.of("TRUNG", "TRUOT").contains(b.getStatus()) && resultYear(b) == year).toList();
        long won = decided.stream().filter(b -> "TRUNG".equals(b.getStatus())).count();

        List<BidTask> myTasks = tasks.findByAssigneeIdAndStatusIn(u.id(), List.of("TODO", "DOING", "BLOCKED"));
        Set<Long> activeIds = active.stream().map(Bid::getId).collect(Collectors.toSet());
        myTasks = myTasks.stream().filter(t -> activeIds.contains(t.getBidId())).toList();
        Set<Long> seen = bs.stream().map(Bid::getId).collect(Collectors.toSet());
        long pendingMine = approvals.findByStatus("PENDING").stream().filter(a -> u.is(a.getApproverRole()) && seen.contains(a.getBidId())).count();

        Map<String, Object> kpis = new LinkedHashMap<>();
        kpis.put("active", active.size());
        kpis.put("late", active.stream().filter(b -> "late".equals(key(flags.get(b.getId())))).count());
        kpis.put("soon", active.stream().filter(b -> "soon".equals(key(flags.get(b.getId())))).count());
        kpis.put("myTasks", myTasks.size());
        kpis.put("myLate", myTasks.stream().filter(t -> t.getDueDate() != null && t.getDueDate().isBefore(today)).count());
        kpis.put("pendingApprovals", pendingMine);
        kpis.put("year", year);
        kpis.put("won", won);
        kpis.put("decided", decided.size());
        kpis.put("winRate", decided.isEmpty() ? null : pct(won, decided.size()));
        kpis.put("dueWeek", active.stream().filter(b -> b.getSubmitDeadline() != null && !b.getSubmitDeadline().isBefore(today) && !b.getSubmitDeadline().isAfter(today.plusDays(7))).count());
        if (money) {
            kpis.put("pipeline", active.stream().map(Bid::getEstValue).filter(Objects::nonNull).reduce(BigDecimal.ZERO, BigDecimal::add));
            kpis.put("wonValue", decided.stream().filter(b -> "TRUNG".equals(b.getStatus())).map(this::wonValue).filter(Objects::nonNull).reduce(BigDecimal.ZERO, BigDecimal::add));
        }

        List<Map<String, Object>> byStage = new ArrayList<>();
        for (int s = 1; s <= 5; s++) {
            int st = s;
            List<Bid> in = active.stream().filter(b -> b.getStage() == st).toList();
            byStage.add(Maps.of("stage", s, "code", "GĐT" + s, "name", BidView.STAGE_NAMES[s], "count", in.size(),
                    "late", in.stream().filter(b -> "late".equals(key(flags.get(b.getId())))).count(),
                    "soon", in.stream().filter(b -> "soon".equals(key(flags.get(b.getId())))).count()));
        }

        List<Map<String, Object>> monthly = new ArrayList<>();
        LocalDate first = today.withDayOfMonth(1).minusMonths(11);
        for (int i = 0; i < 12; i++) {
            LocalDate m = first.plusMonths(i);
            List<Bid> dec = bs.stream().filter(b -> Set.of("TRUNG", "TRUOT").contains(b.getStatus()) && resultYear(b) == m.getYear() && resultMonth(b) == m.getMonthValue()).toList();
            monthly.add(Maps.of("month", String.format("%02d/%d", m.getMonthValue(), m.getYear()),
                    "created", bs.stream().filter(b -> b.getCreatedAt().getYear() == m.getYear() && b.getCreatedAt().getMonthValue() == m.getMonthValue()).count(),
                    "won", dec.stream().filter(b -> "TRUNG".equals(b.getStatus())).count(),
                    "lost", dec.stream().filter(b -> "TRUOT".equals(b.getStatus())).count()));
        }

        Map<String, String> inv = ref.names("INVESTOR");
        List<Map<String, Object>> byInvestor = bs.stream().collect(Collectors.groupingBy(b -> inv.getOrDefault(b.getInvestorCode(), "—"))).entrySet().stream()
                .map(e -> Maps.of("name", e.getKey(), "total", e.getValue().size(),
                        "active", e.getValue().stream().filter(b -> "DANG".equals(b.getStatus())).count(),
                        "won", e.getValue().stream().filter(b -> "TRUNG".equals(b.getStatus())).count(),
                        "lost", e.getValue().stream().filter(b -> "TRUOT".equals(b.getStatus())).count()))
                .sorted(Comparator.comparing((Map<String, Object> m) -> -((Number) m.get("total")).longValue())).limit(6).toList();

        List<Map<String, Object>> upcoming = bidService.rows(active.stream().filter(b -> b.getSubmitDeadline() != null && !b.getSubmitDeadline().isBefore(today)
                        && !b.getSubmitDeadline().isAfter(today.plusDays(30))).sorted(Comparator.comparing(Bid::getSubmitDeadline)).limit(8).toList(), ac)
                .stream().map(this::flatRow).map(m -> Maps.of("code", m.get("code"), "name", m.get("name"), "investor", m.get("investor"),
                        "deadline", m.get("submitDeadline"), "daysLeft", ChronoUnit.DAYS.between(today, (LocalDate) m.get("submitDeadline")),
                        "stage", m.get("stageLabel"), "flag", m.get("flag"))).toList();

        List<Map<String, Object>> recent = bs.stream().filter(b -> Set.of("TRUNG", "TRUOT").contains(b.getStatus()))
                .sorted(Comparator.comparing((Bid b) -> b.getUpdatedAt()).reversed()).limit(6)
                .map(b -> Maps.of("code", b.getCode(), "name", b.getName(), "status", b.getStatus(), "label", BidView.resultLabel(b),
                        "investor", inv.getOrDefault(b.getInvestorCode(), b.getInvestorCode()), "value", money ? wonValue(b) : null)).toList();

        return Maps.of("money", money, "scope", scopeLabel(ac), "kpis", kpis, "byStage", byStage, "monthly", monthly,
                "byInvestor", byInvestor, "upcoming", upcoming, "recent", recent);
    }

    // =========================================================== tien ich
    private static Map<String, Object> sum(List<Map<String, Object>> rows, List<Col> cols, String... keys) {
        Map<String, Object> t = new LinkedHashMap<>();
        Set<String> present = cols.stream().map(Col::key).collect(Collectors.toSet());
        for (String k : keys) {
            if (!present.contains(k)) continue;
            t.put(k, rows.stream().map(m -> Maps.dec(m.get(k))).filter(Objects::nonNull).reduce(BigDecimal.ZERO, BigDecimal::add));
        }
        return t;
    }

    private static Object key(Map<String, Object> f) { return f == null ? null : f.get("key"); }

    private static BigDecimal pct(long a, long b) {
        return b == 0 ? BigDecimal.ZERO : BigDecimal.valueOf(a * 100.0 / b).setScale(1, RoundingMode.HALF_UP);
    }

    private static BigDecimal round1(double v) { return BigDecimal.valueOf(v).setScale(1, RoundingMode.HALF_UP); }

    private static LocalDate date(String s) { return s == null || s.isBlank() ? null : LocalDate.parse(s.substring(0, 10)); }

    private static boolean blank(String s) { return s == null || s.isBlank(); }
}
