package vn.siam.bidding.bid;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.FileSystemResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;
import vn.siam.bidding.audit.AuditService;
import vn.siam.bidding.bid.BidRepos.*;
import vn.siam.bidding.catalog.RefData;
import vn.siam.bidding.common.ApiException;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.iam.PermResource;
import vn.siam.bidding.iam.Repos.PermResourceRepo;
import vn.siam.bidding.iam.User;
import vn.siam.bidding.notification.NotificationService;
import vn.siam.bidding.security.AccessService;
import vn.siam.bidding.security.AccessService.Ctx;
import vn.siam.bidding.security.AccessService.Level;
import vn.siam.bidding.security.AuthUser;
import vn.siam.bidding.task.PlanService;

import java.io.IOException;
import java.math.BigDecimal;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.*;
import java.util.stream.Collectors;

@Service
public class BidService {
    final BidRepo bids;
    final BidUnitCardRepo cards;
    final BidPriceRepo prices;
    final BidCostRepo costs;
    final BidApprovalRepo approvals;
    final BidPostStepRepo posts;
    final BidTaskRepo tasks;
    final BidCommentRepo comments;
    final BidActivityRepo activities;
    final BidFileRepo files;
    final BidStageLogRepo stageLogs;
    final PermResourceRepo resources;
    final AccessService access;
    final BidView views;
    final PlanService plan;
    final RefData ref;
    final AuditService audit;
    final NotificationService notify;
    private final Path storage;

    public BidService(BidRepo bids, BidUnitCardRepo cards, BidPriceRepo prices, BidCostRepo costs, BidApprovalRepo approvals,
                      BidPostStepRepo posts, BidTaskRepo tasks, BidCommentRepo comments, BidActivityRepo activities, BidFileRepo files,
                      BidStageLogRepo stageLogs, PermResourceRepo resources, AccessService access, BidView views, PlanService plan,
                      RefData ref, AuditService audit, NotificationService notify, @Value("${app.storage.dir}") String storageDir) {
        this.bids = bids;
        this.cards = cards;
        this.prices = prices;
        this.costs = costs;
        this.approvals = approvals;
        this.posts = posts;
        this.tasks = tasks;
        this.comments = comments;
        this.activities = activities;
        this.files = files;
        this.stageLogs = stageLogs;
        this.resources = resources;
        this.access = access;
        this.views = views;
        this.plan = plan;
        this.ref = ref;
        this.audit = audit;
        this.notify = notify;
        this.storage = Paths.get(storageDir).toAbsolutePath();
    }

    // ============================ tien ich chung ============================
    public Bid load(String idOrCode) {
        Optional<Bid> b = idOrCode.matches("\\d+") ? bids.findById(Long.parseLong(idOrCode)) : bids.findByCode(idOrCode);
        return b.orElseThrow(() -> ApiException.notFound("Không tìm thấy gói thầu " + idOrCode));
    }

    public void act(Long bidId, Long userId, String action, String detail) {
        BidActivity a = new BidActivity();
        a.setBidId(bidId);
        a.setActorId(userId);
        a.setAction(action);
        a.setDetail(detail);
        activities.save(a);
    }

    public String link(Bid b, String zone) { return "/bids/" + b.getCode() + (zone == null ? "" : "#" + zone); }

    public void notifyOwner(Bid b, String title, String body, String tone) {
        notify.notifyUser(b.getOwnerId(), b.getCode() + " · " + title, body, link(b, null), tone);
    }

    /** Doi giai doan: ghi nhat ky giai doan va tinh lai han giai doan */
    public void setStage(Bid b, int stage, String sub) {
        if (stage != b.getStage()) {
            stageLogs.findFirstByBidIdAndLeftAtIsNullOrderByEnteredAtDesc(b.getId()).ifPresent(l -> l.setLeftAt(OffsetDateTime.now()));
            BidStageLog l = new BidStageLog();
            l.setBidId(b.getId());
            l.setStage(stage);
            stageLogs.save(l);
            b.setStage(stage);
            b.setStageDue(stage == 5 ? LocalDate.now().plusDays(ref.sla("gdt5", 14)) : plan.stageEnd(b.getSubmitDeadline(), stage));
        }
        b.setSubStatus(sub);
        b.setUpdatedAt(OffsetDateTime.now());
    }

    public void closeStageLog(Bid b) {
        stageLogs.findFirstByBidIdAndLeftAtIsNullOrderByEnteredAtDesc(b.getId()).ifPresent(l -> l.setLeftAt(OffsetDateTime.now()));
    }

    private Map<Long, String> names() {
        Map<Long, String> m = new HashMap<>();
        ref.userMap().forEach((id, u) -> m.put(id, u.getFullName()));
        return m;
    }

    /** Dong tom tat 1 goi cho danh sach, Viec cua toi, Phe duyet */
    public Map<String, Object> row(Bid b, Ctx ac, List<BidUnitCard> cs, List<BidApproval> aps, Map<Long, String> names,
                                   Map<String, String> inv, Map<String, String> reg, Map<String, String> met, Map<String, String> prod) {
        BidView.View v = views.view(b, cs, aps, names);
        boolean price = ac.area(b, "gdt3-gia").atLeast(Level.VIEW);
        return Maps.of("id", b.getId(), "code", b.getCode(), "name", b.getName(),
                "investor", inv.getOrDefault(b.getInvestorCode(), b.getInvestorCode()), "investorCode", b.getInvestorCode(),
                "region", reg.getOrDefault(b.getRegionCode(), b.getRegionCode()), "regionCode", b.getRegionCode(),
                "method", met.getOrDefault(b.getMethodCode(), b.getMethodCode()), "methodCode", b.getMethodCode(),
                "product", prod.getOrDefault(b.getProductCode(), b.getProductCode()), "quantity", b.getQuantity(),
                "estValue", price ? b.getEstValue() : null, "priceRestricted", !price,
                "submitDeadline", b.getSubmitDeadline(), "stage", b.getStage(), "stageName", BidView.STAGE_NAMES[b.getStage()],
                "subStatus", b.getSubStatus(), "status", b.getStatus(), "result", BidView.resultLabel(b),
                "ownerId", b.getOwnerId(), "owner", names.get(b.getOwnerId()), "stageDue", b.getStageDue(),
                "view", v.toMap(), "flag", views.flag(b), "active", b.isActive(), "mine", ac.isMine(b));
    }

    // ============================ danh sach ============================
    public List<Bid> visible(Ctx ac) {
        return bids.findAll().stream().filter(ac::sees).sorted(Comparator.comparing(Bid::getCode).reversed()).toList();
    }

    public List<Map<String, Object>> list(AuthUser u, Map<String, String> f) {
        access.require(u, "p-bids", Level.VIEW);
        Ctx ac = access.ctx(u);
        List<Bid> bs = visible(ac);
        String q = Optional.ofNullable(f.get("q")).orElse("").trim().toLowerCase();
        bs = bs.stream()
                .filter(b -> q.isEmpty() || b.getCode().toLowerCase().contains(q) || b.getName().toLowerCase().contains(q))
                .filter(b -> blank(f.get("stage")) || String.valueOf(b.getStage()).equals(f.get("stage")))
                .filter(b -> blank(f.get("status")) || b.getStatus().equals(f.get("status")))
                .filter(b -> blank(f.get("region")) || f.get("region").equals(b.getRegionCode()))
                .filter(b -> blank(f.get("investor")) || f.get("investor").equals(b.getInvestorCode()))
                .filter(b -> !"true".equals(f.get("mine")) || ac.isMine(b))
                .filter(b -> !"true".equals(f.get("active")) || b.isActive())
                .toList();
        return rows(bs, ac).stream()
                .filter(r -> blank(f.get("flag")) || (r.get("flag") instanceof Map<?, ?> fl && f.get("flag").equals(fl.get("key"))))
                .toList();
    }

    public List<Map<String, Object>> rows(List<Bid> bs, Ctx ac) {
        Set<Long> ids = bs.stream().map(Bid::getId).collect(Collectors.toSet());
        Map<Long, List<BidUnitCard>> cm = cards.findByBidIdIn(ids).stream().collect(Collectors.groupingBy(BidUnitCard::getBidId));
        Map<Long, List<BidApproval>> am = approvals.findByBidIdInAndStatus(ids, "PENDING").stream().collect(Collectors.groupingBy(BidApproval::getBidId));
        Map<Long, String> names = names();
        Map<String, String> inv = ref.names("INVESTOR"), reg = ref.names("REGION"), met = ref.names("METHOD"), prod = ref.names("PRODUCT");
        return bs.stream().map(b -> row(b, ac, cm.getOrDefault(b.getId(), List.of()), am.getOrDefault(b.getId(), List.of()), names, inv, reg, met, prod)).toList();
    }

    /** Pipeline: cot GĐT1..GĐT5 + Ket thuc */
    public List<Map<String, Object>> pipeline(AuthUser u) {
        List<Map<String, Object>> all = list(u, Map.of());
        List<Map<String, Object>> cols = new ArrayList<>();
        for (int s = 1; s <= 5; s++) {
            int st = s;
            cols.add(Maps.of("key", "GĐT" + s, "name", BidView.STAGE_NAMES[s],
                    "items", all.stream().filter(r -> Boolean.TRUE.equals(r.get("active")) && ((Integer) r.get("stage")) == st).toList()));
        }
        cols.add(Maps.of("key", "END", "name", "Kết thúc", "items", all.stream().filter(r -> !Boolean.TRUE.equals(r.get("active"))).toList()));
        return cols;
    }

    // ============================ tao / sua ============================
    @Transactional
    public Map<String, Object> create(AuthUser u, Map<String, Object> b) {
        access.require(u, "p-bids", Level.EDIT);
        Bid x = new Bid();
        x.setName(req(b, "name"));
        x.setProductCode(Maps.str(b, "productCode"));
        x.setQuantity(b.get("quantity") instanceof Number n ? n.intValue() : null);
        x.setInvestorCode(Maps.str(b, "investorCode"));
        x.setMethodCode(Maps.str(b, "methodCode"));
        x.setRegionCode(Maps.str(b, "regionCode"));
        x.setEstValue(Optional.ofNullable(Maps.dec(b.get("estValue"))).orElse(BigDecimal.ZERO));
        String dl = Maps.str(b, "submitDeadline");
        if (dl == null || dl.isBlank()) throw ApiException.bad("Cần hạn nộp thầu");
        x.setSubmitDeadline(LocalDate.parse(dl));
        if (!x.getSubmitDeadline().isAfter(LocalDate.now())) throw ApiException.bad("Hạn nộp thầu phải sau hôm nay");
        Long owner = Maps.lng(b, "ownerId");
        if (owner == null || u.is("nv")) owner = u.id();
        x.setOwnerId(owner);
        User ou = ref.userMap().get(owner);
        if (ou == null) throw ApiException.bad("Người phụ trách không hợp lệ");
        x.setDepartmentId(ou.getDepartmentId());
        x.setCreatedBy(u.id());
        int year = LocalDate.now().getYear();
        x.setCode(String.format("GT-%d-%03d", year, bids.maxSeq("GT-" + year + "-%") + 1));
        x.setPlanConfirmed(u.is("tb"));
        bids.save(x);
        x.setStage(0);
        setStage(x, 1, "g1-moi");
        @SuppressWarnings("unchecked") Map<String, Map<String, Object>> ov = (Map<String, Map<String, Object>>) b.getOrDefault("plan", Map.of());
        plan.generate(x, ov);
        if (x.isPlanConfirmed()) plan.complete(x.getId(), u.id(), "T0.1");
        else notify.notify(ref.usersOfRole("tb"), x.getCode() + " · Chờ xác nhận phân công", "Gói mới do " + u.fullName() + " tạo", link(x, "ke-hoach"), "warning");
        if (!Objects.equals(owner, u.id())) notify.notifyUser(owner, x.getCode() + " · Bạn được giao phụ trách gói", x.getName(), link(x, null), "info");
        act(x.getId(), u.id(), "Tạo gói thầu", x.getName());
        audit.log("DATA", "Tạo gói thầu", x.getCode(), x.getName());
        return detail(u, x.getCode());
    }

    @Transactional
    public Map<String, Object> update(AuthUser u, String id, Map<String, Object> b) {
        Bid x = load(id);
        Ctx ac = access.ctx(u);
        ac.requireArea(x, "tongquan", Level.EDIT);
        List<String> changed = new ArrayList<>();
        if (b.containsKey("name")) { x.setName(req(b, "name")); changed.add("tên"); }
        if (b.containsKey("productCode")) { x.setProductCode(Maps.str(b, "productCode")); changed.add("cấu hình"); }
        if (b.containsKey("quantity")) { x.setQuantity(b.get("quantity") instanceof Number n ? n.intValue() : null); changed.add("số lượng"); }
        if (b.containsKey("investorCode")) { x.setInvestorCode(Maps.str(b, "investorCode")); changed.add("chủ đầu tư"); }
        if (b.containsKey("methodCode")) { x.setMethodCode(Maps.str(b, "methodCode")); changed.add("hình thức"); }
        if (b.containsKey("regionCode")) { x.setRegionCode(Maps.str(b, "regionCode")); changed.add("vùng nuôi"); }
        if (b.containsKey("estValue")) {
            ac.requireArea(x, "gdt3-gia", Level.EDIT);
            x.setEstValue(Optional.ofNullable(Maps.dec(b.get("estValue"))).orElse(BigDecimal.ZERO));
            changed.add("giá trị dự kiến");
        }
        if (b.containsKey("submitDeadline")) {
            x.setSubmitDeadline(LocalDate.parse(req(b, "submitDeadline")));
            if (x.getStage() <= 4 && "DANG".equals(x.getStatus())) x.setStageDue(plan.stageEnd(x.getSubmitDeadline(), x.getStage()));
            changed.add("hạn nộp");
        }
        if (b.containsKey("ownerId")) {
            if (!u.is("tb")) throw ApiException.forbidden("Chỉ Trưởng Ban đấu thầu đổi người phụ trách");
            Long o = Maps.lng(b, "ownerId");
            User ou = ref.userMap().get(o);
            if (ou == null) throw ApiException.bad("Người phụ trách không hợp lệ");
            x.setOwnerId(o);
            x.setDepartmentId(ou.getDepartmentId());
            plan.reassignOwner(x.getId(), o);
            notify.notifyUser(o, x.getCode() + " · Bạn được giao phụ trách gói", x.getName(), link(x, null), "info");
            changed.add("người phụ trách");
        }
        x.setUpdatedAt(OffsetDateTime.now());
        act(x.getId(), u.id(), "Cập nhật thông tin gói", String.join(", ", changed));
        return detail(u, x.getCode());
    }

    // ============================ chi tiet ============================
    public Map<String, Object> detail(AuthUser u, String id) {
        Bid b = load(id);
        Ctx ac = access.ctx(u);
        ac.requireSees(b);
        Map<Long, String> names = names();
        List<BidUnitCard> cs = cards.findByBidId(b.getId());
        List<BidApproval> aps = approvals.findByBidIdOrderByRoundAscLevelAsc(b.getId());
        BidView.View v = views.view(b, cs, aps.stream().filter(a -> "PENDING".equals(a.getStatus())).toList(), names);

        Map<String, String> acc = new LinkedHashMap<>();
        for (PermResource r : resources.findAllByOrderBySortAsc()) if ("AREA".equals(r.getGrp())) acc.put(r.getCode(), ac.area(b, r.getCode()).name());
        List<String> restricted = acc.entrySet().stream().filter(e -> "NONE".equals(e.getValue())).map(Map.Entry::getKey).toList();
        boolean price = can(acc, "gdt3-gia", Level.VIEW);

        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", b.getId());
        m.put("code", b.getCode());
        m.put("name", b.getName());
        m.put("productCode", b.getProductCode());
        m.put("product", ref.name("PRODUCT", b.getProductCode()));
        m.put("quantity", b.getQuantity());
        m.put("investorCode", b.getInvestorCode());
        m.put("investor", ref.name("INVESTOR", b.getInvestorCode()));
        m.put("methodCode", b.getMethodCode());
        m.put("method", ref.name("METHOD", b.getMethodCode()));
        m.put("regionCode", b.getRegionCode());
        m.put("region", ref.name("REGION", b.getRegionCode()));
        m.put("estValue", price ? b.getEstValue() : null);
        m.put("submitDeadline", b.getSubmitDeadline());
        m.put("stage", b.getStage());
        m.put("stageName", BidView.STAGE_NAMES[b.getStage()]);
        m.put("stages", stages(b));
        m.put("subStatus", b.getSubStatus());
        m.put("status", b.getStatus());
        m.put("result", BidView.resultLabel(b));
        m.put("active", b.isActive());
        m.put("ownerId", b.getOwnerId());
        m.put("owner", names.get(b.getOwnerId()));
        m.put("department", ref.deptName(b.getDepartmentId()));
        m.put("stageDue", b.getStageDue());
        m.put("reason", b.getReason());
        m.put("createdAt", b.getCreatedAt());
        m.put("createdBy", names.get(b.getCreatedBy()));
        m.put("planConfirmed", b.isPlanConfirmed());
        m.put("view", v.toMap());
        m.put("flag", views.flag(b));
        m.put("mine", ac.isMine(b));
        m.put("access", acc);
        m.put("restricted", restricted);

        if (can(acc, "gdt1", Level.VIEW)) m.put("screening", b.getScreening());
        // GĐT2: 3 the
        List<Map<String, Object>> cardDtos = new ArrayList<>();
        for (String unit : BidView.UNITS) {
            String area = BidView.UNIT_AREA.get(unit);
            if (!can(acc, area, Level.VIEW)) continue;
            BidUnitCard c = cs.stream().filter(x -> unit.equals(x.getUnit())).findFirst().orElse(null);
            cardDtos.add(c == null ? Maps.of("unit", unit, "unitName", BidView.UNIT_NAME.get(unit), "area", area, "status", "CHUA")
                    : Maps.of("unit", unit, "unitName", BidView.UNIT_NAME.get(unit), "area", area, "status", c.getStatus(),
                    "assigneeId", c.getAssigneeId(), "assignee", names.get(c.getAssigneeId()), "requestedAt", c.getRequestedAt(),
                    "requestedBy", names.get(c.getRequestedBy()), "dueDate", c.getDueDate(), "sentAt", c.getSentAt(), "result", c.getResult(),
                    "lockedAt", c.getLockedAt(), "lockedBy", names.get(c.getLockedBy()), "note", c.getNote()));
        }
        m.put("cards", cardDtos);
        // GĐT3: gia, hieu qua
        BidPrice pr = prices.findById(b.getId()).orElse(null);
        if (price) m.put("price", pr == null ? null : priceDto(pr, names));
        if (can(acc, "gdt3-hq", Level.VIEW)) m.put("hq", hqDto(b, pr, costs.findById(b.getId()).orElse(null), names));
        // GĐT4: chuoi duyet, ket qua
        if (can(acc, "gdt4", Level.VIEW)) {
            m.put("approvals", aps.stream().map(a -> approvalDto(a, names)).toList());
            m.put("bidResult", maskResult(b.getResult(), price));
            m.put("analysis", maskResult(b.getAnalysis(), price));
        }
        // GĐT5: sau thau
        if ("TRUNG".equals(b.getStatus())) {
            Map<String, BidPostStep> ps = new HashMap<>();
            posts.findByBidIdOrderByStepCodeAsc(b.getId()).forEach(p -> ps.put(p.getStepCode(), p));
            List<Map<String, Object>> steps = new ArrayList<>();
            for (BidView.PostStep s : BidView.POST_STEPS) {
                BidPostStep p = ps.get(s.code());
                boolean see = can(acc, s.area(), Level.VIEW);
                Map<String, Object> data = p == null || !see ? null : maskResult(p.getData(), price);
                steps.add(Maps.of("code", s.code(), "name", s.name(), "area", s.area(), "status", p == null ? "TODO" : p.getStatus(),
                        "restricted", !see, "data", data, "doneAt", p == null ? null : p.getDoneAt(), "doneBy", p == null ? null : names.get(p.getDoneBy()),
                        "phase", s.code().compareTo("5.3") <= 0 ? "Giai đoạn 2 của dự án" : "Giai đoạn 3 của dự án"));
            }
            m.put("postSteps", steps);
        }
        if (can(acc, "ke-hoach", Level.VIEW)) m.put("plan", plan.planOf(b));
        m.put("files", fileDtos(b, acc, names));
        m.put("actions", workflow.available(u, b, ac));
        return m;
    }

    /** BidWorkflow phu thuoc BidService nen tiem tre (@Lazy) de tranh vong */
    private BidWorkflow workflow;

    @org.springframework.beans.factory.annotation.Autowired
    public void setWorkflow(@org.springframework.context.annotation.Lazy BidWorkflow workflow) { this.workflow = workflow; }

    private List<Map<String, Object>> stages(Bid b) {
        List<Map<String, Object>> out = new ArrayList<>();
        for (int i = 1; i <= 5; i++) {
            String st = i < b.getStage() ? "done" : i > b.getStage() ? "todo"
                    : "TRUNG".equals(b.getStatus()) ? ("g5-xong".equals(b.getSubStatus()) ? "done" : "cur")
                    : "TRUOT".equals(b.getStatus()) ? "fail" : "DONG".equals(b.getStatus()) ? "closed" : "cur";
            out.add(Maps.of("n", i, "code", "GĐT" + i, "name", BidView.STAGE_NAMES[i], "state", st));
        }
        return out;
    }

    static boolean can(Map<String, String> acc, String area, Level min) { return Level.of(acc.getOrDefault(area, "NONE")).atLeast(min); }

    /** An cac truong tien khi khong co quyen gia */
    @SuppressWarnings("unchecked")
    static Map<String, Object> maskResult(Map<String, Object> src, boolean price) {
        if (src == null) return null;
        if (price) return src;
        Map<String, Object> m = new LinkedHashMap<>();
        src.forEach((k, v) -> {
            String kl = k.toLowerCase();
            boolean money = kl.contains("price") || kl.contains("gia") || kl.contains("value") || kl.contains("amount") || kl.contains("cost") || kl.contains("guarantee");
            m.put(k, money ? "Giới hạn theo quyền" : v instanceof Map<?, ?> sub ? maskResult((Map<String, Object>) sub, false) : v);
        });
        return m;
    }

    Map<String, Object> priceDto(BidPrice p, Map<Long, String> names) {
        return Maps.of("version", p.getVersion(), "total", p.getTotal(), "items", HqCalc.withAmounts(p.getItems()), "locked", p.isLocked(),
                "updatedBy", names.get(p.getUpdatedBy()), "updatedAt", p.getUpdatedAt());
    }

    Map<String, Object> hqDto(Bid b, BidPrice p, BidCost c, Map<Long, String> names) {
        BigDecimal price = p != null ? p.getTotal() : b.getEstValue();
        HqCalc.Result r = HqCalc.calc(price, c == null ? List.of() : c.getRows(), ref.hqMin(), ref.hqBuf());
        boolean stale = c != null && "XACNHAN".equals(c.getStatus()) && p != null && !Objects.equals(c.getPriceVersion(), p.getVersion());
        return Maps.of("rows", HqCalc.withAmounts(c == null ? List.of() : c.getRows()), "status", c == null ? "CHUA" : stale ? "HET_HIEU_LUC" : c.getStatus(),
                "calc", r.toMap(), "threshold", Maps.of("min", ref.hqMin(), "buf", ref.hqBuf()), "explanation", c == null ? null : c.getExplanation(),
                "confirmedBy", c == null ? null : names.get(c.getConfirmedBy()), "confirmedAt", c == null ? null : c.getConfirmedAt(),
                "priceSource", p != null ? "Bảng giá dự thầu v" + p.getVersion() : "Giá trị dự kiến của gói", "groups", ref.names("COST"));
    }

    Map<String, Object> approvalDto(BidApproval a, Map<Long, String> names) {
        return Maps.of("id", a.getId(), "round", a.getRound(), "level", a.getLevel(), "approverRole", a.getApproverRole(),
                "approverRoleName", BidView.roleLabel(a.getApproverRole()), "approver", names.get(a.getApproverId()), "status", a.getStatus(),
                "comment", a.getComment(), "activatedAt", a.getActivatedAt(), "actedAt", a.getActedAt());
    }

    // ============================ gia, hieu qua ============================
    @Transactional
    public Map<String, Object> savePrice(AuthUser u, String id, Map<String, Object> body) {
        Bid b = load(id);
        Ctx ac = access.ctx(u);
        if (!ac.area(b, "gdt3-gia").atLeast(Level.EDIT)) {
            audit.warn("PRICE", "Bị từ chối", b.getCode() + " · Bảng giá dự thầu", "Không có quyền sửa hồ sơ giá");
            throw ApiException.forbidden("Giới hạn theo quyền: khu Giá chỉ dành cho Ban đấu thầu và lãnh đạo");
        }
        if (!(b.getStage() == 3 || "g4-tra".equals(b.getSubStatus()))) throw ApiException.bad("Chỉ sửa giá khi đang lập HSDT hoặc bị trả lại");
        BidPrice p = prices.findById(b.getId()).orElseGet(() -> {
            BidPrice x = new BidPrice();
            x.setBidId(b.getId());
            x.setVersion(0);
            return x;
        });
        if (p.isLocked()) throw ApiException.bad("Bảng giá đã chốt, mở chốt trước khi sửa");
        @SuppressWarnings("unchecked") List<Map<String, Object>> items = (List<Map<String, Object>>) body.getOrDefault("items", List.of());
        BigDecimal total = items.stream().map(HqCalc::amount).reduce(BigDecimal.ZERO, BigDecimal::add);
        p.setItems(items);
        p.setTotal(total);
        p.setVersion(p.getVersion() + 1);
        p.setUpdatedBy(u.id());
        p.setUpdatedAt(OffsetDateTime.now());
        prices.save(p);
        costs.findById(b.getId()).ifPresent(c -> { if ("XACNHAN".equals(c.getStatus())) c.setStatus("CHO"); });
        act(b.getId(), u.id(), "Cập nhật bảng giá dự thầu", "Phiên bản " + p.getVersion());
        audit.log("PRICE", "Sửa hồ sơ giá", b.getCode() + " · Bảng giá v" + p.getVersion(), null);
        return priceDto(p, names());
    }

    @Transactional
    public Map<String, Object> saveCost(AuthUser u, String id, Map<String, Object> body) {
        Bid b = load(id);
        Ctx ac = access.ctx(u);
        if (!ac.area(b, "gdt3-hq").atLeast(Level.EDIT)) {
            audit.warn("PRICE", "Bị từ chối", b.getCode() + " · Hiệu quả kinh doanh", "Không có quyền sửa");
            throw ApiException.forbidden("Giới hạn theo quyền");
        }
        if (!(b.getStage() == 3 || "g4-tra".equals(b.getSubStatus()))) throw ApiException.bad("Chỉ sửa hiệu quả khi đang lập HSDT hoặc bị trả lại");
        BidCost c = costs.findById(b.getId()).orElseGet(() -> {
            BidCost x = new BidCost();
            x.setBidId(b.getId());
            return x;
        });
        @SuppressWarnings("unchecked") List<Map<String, Object>> rows = (List<Map<String, Object>>) body.getOrDefault("rows", List.of());
        c.setRows(rows);
        c.setStatus("DANG");
        if (body.containsKey("explanation")) c.setExplanation(Maps.str(body, "explanation"));
        c.setUpdatedAt(OffsetDateTime.now());
        costs.save(c);
        plan.reopen(b.getId(), "T3.4", "T3.5");
        act(b.getId(), u.id(), "Cập nhật hiệu quả kinh doanh", rows.size() + " dòng chi phí");
        audit.log("PRICE", "Sửa hiệu quả kinh doanh", b.getCode(), null);
        return hqDto(b, prices.findById(b.getId()).orElse(null), c, names());
    }

    // ============================ the GĐT2 (sua phan cong) ============================
    @Transactional
    public void updateCard(AuthUser u, String id, String unit, Map<String, Object> body) {
        Bid b = load(id);
        Ctx ac = access.ctx(u);
        ac.requireArea(b, "tongquan", Level.EDIT);
        ac.requireArea(b, BidView.UNIT_AREA.get(unit), Level.EDIT);
        BidUnitCard c = cards.findByBidIdAndUnit(b.getId(), unit).orElseThrow(() -> ApiException.notFound("Chưa có thẻ " + unit));
        if (body.containsKey("assigneeId")) {
            c.setAssigneeId(Maps.lng(body, "assigneeId"));
            plan.reassignRole(b.getId(), unit, c.getAssigneeId());
            notify.notifyUser(c.getAssigneeId(), b.getCode() + " · Bạn được giao thẻ " + BidView.UNIT_NAME.get(unit), b.getName(), link(b, BidView.UNIT_AREA.get(unit)), "info");
        }
        if (body.containsKey("dueDate")) c.setDueDate(Maps.str(body, "dueDate") == null ? null : LocalDate.parse(Maps.str(body, "dueDate")));
        if (body.containsKey("note")) c.setNote(Maps.str(body, "note"));
        act(b.getId(), u.id(), "Sửa phân công thẻ " + BidView.UNIT_NAME.get(unit), null);
    }

    // ============================ viec trong ke hoach ============================
    @Transactional
    public Map<String, Object> updateTask(AuthUser u, String id, Long taskId, Map<String, Object> body) {
        Bid b = load(id);
        Ctx ac = access.ctx(u);
        ac.requireSees(b);
        BidTask t = tasks.findById(taskId).filter(x -> x.getBidId().equals(b.getId())).orElseThrow(() -> ApiException.notFound("Không tìm thấy việc"));
        boolean manager = ac.area(b, "ke-hoach").atLeast(Level.EDIT);
        boolean assignee = u.id().equals(t.getAssigneeId());
        if (!manager && !assignee) throw ApiException.forbidden("Chỉ người được giao hoặc Ban đấu thầu cập nhật việc này");
        if (body.containsKey("status")) {
            String s = Maps.str(body, "status");
            if (!Set.of("TODO", "DOING", "DONE", "BLOCKED", "SKIPPED").contains(s)) throw ApiException.bad("Trạng thái việc không hợp lệ");
            if ("SKIPPED".equals(s) && (t.isRequired() || !manager)) throw ApiException.bad("Không bỏ được việc bắt buộc");
            if ("BLOCKED".equals(s) && blank(Maps.str(body, "note"))) throw ApiException.bad("Ghi lý do bị chặn");
            t.setStatus(s);
            if ("DONE".equals(s)) { t.setDoneAt(OffsetDateTime.now()); t.setDoneBy(u.id()); }
            if ("BLOCKED".equals(s)) notify.notify(ref.usersOfRole("tb"), b.getCode() + " · Việc bị chặn", t.getName() + ": " + Maps.str(body, "note"), link(b, "ke-hoach"), "danger");
        }
        if (body.containsKey("note")) t.setNote(Maps.str(body, "note"));
        if (body.containsKey("assigneeId") || body.containsKey("dueDate")) {
            if (!manager) throw ApiException.forbidden("Chỉ Ban đấu thầu đổi người hoặc hạn");
            if (body.containsKey("assigneeId")) {
                t.setAssigneeId(Maps.lng(body, "assigneeId"));
                notify.notifyUser(t.getAssigneeId(), b.getCode() + " · Được giao việc trong kế hoạch", t.getName(), link(b, "ke-hoach"), "info");
            }
            if (body.containsKey("dueDate")) t.setDueDate(blank(Maps.str(body, "dueDate")) ? null : LocalDate.parse(Maps.str(body, "dueDate")));
        }
        act(b.getId(), u.id(), "Cập nhật việc " + t.getCode(), t.getName() + " → " + t.getStatus());
        return plan.planOf(b);
    }

    // ============================ trao doi, nhat ky ============================
    public List<Map<String, Object>> comments(AuthUser u, String id) {
        Bid b = load(id);
        access.ctx(u).requireSees(b);
        Map<Long, String> names = names();
        return comments.findByBidIdOrderByCreatedAtAsc(b.getId()).stream().map(c -> Maps.of("id", c.getId(), "author", names.get(c.getAuthorId()),
                "authorId", c.getAuthorId(), "text", c.getText(), "createdAt", c.getCreatedAt())).toList();
    }

    @Transactional
    public List<Map<String, Object>> addComment(AuthUser u, String id, String text) {
        Bid b = load(id);
        access.ctx(u).requireSees(b);
        if (blank(text)) throw ApiException.bad("Nội dung trống");
        BidComment c = new BidComment();
        c.setBidId(b.getId());
        c.setAuthorId(u.id());
        c.setText(text.trim());
        comments.save(c);
        if (!u.id().equals(b.getOwnerId())) notify.notifyUser(b.getOwnerId(), b.getCode() + " · Trao đổi mới", u.fullName() + ": " + text, link(b, null), "info");
        return comments(u, id);
    }

    public List<Map<String, Object>> activity(AuthUser u, String id) {
        Bid b = load(id);
        access.ctx(u).requireSees(b);
        Map<Long, String> names = names();
        return activities.findTop50ByBidIdOrderByCreatedAtDesc(b.getId()).stream().map(a -> Maps.of("action", a.getAction(), "detail", a.getDetail(),
                "actor", names.get(a.getActorId()), "at", a.getCreatedAt())).toList();
    }

    // ============================ tep ============================
    private List<Map<String, Object>> fileDtos(Bid b, Map<String, String> acc, Map<Long, String> names) {
        return files.findByBidIdOrderByUploadedAtDesc(b.getId()).stream().filter(f -> can(acc, f.getArea(), Level.VIEW))
                .map(f -> Maps.of("id", f.getId(), "area", f.getArea(), "fileName", f.getFileName(), "size", f.getSizeBytes(),
                        "version", f.getVersion(), "uploadedBy", names.get(f.getUploadedBy()), "uploadedAt", f.getUploadedAt())).toList();
    }

    @Transactional
    public Map<String, Object> upload(AuthUser u, String id, String area, MultipartFile file) throws IOException {
        Bid b = load(id);
        Ctx ac = access.ctx(u);
        if (!ac.area(b, area).atLeast(Level.EDIT)) {
            if ("gdt3-gia".equals(area) || "gdt3-hq".equals(area)) audit.warn("PRICE", "Bị từ chối", b.getCode() + " · " + file.getOriginalFilename(), "Tải lên khu giá không có quyền");
            throw ApiException.forbidden("Giới hạn theo quyền: bạn không sửa được khu này");
        }
        if (file.isEmpty()) throw ApiException.bad("Tệp trống");
        String name = Paths.get(Optional.ofNullable(file.getOriginalFilename()).orElse("tep")).getFileName().toString();
        int ver = files.findByBidIdAndAreaAndFileName(b.getId(), area, name).stream().mapToInt(BidFile::getVersion).max().orElse(0) + 1;
        Path dir = storage.resolve(b.getCode()).resolve(area);
        Files.createDirectories(dir);
        Path target = dir.resolve("v" + ver + "_" + UUID.randomUUID().toString().substring(0, 8) + "_" + name.replaceAll("[^\\w.\\-]", "_"));
        file.transferTo(target);
        BidFile f = new BidFile();
        f.setBidId(b.getId());
        f.setArea(area);
        f.setFileName(name);
        f.setContentType(file.getContentType());
        f.setSizeBytes(file.getSize());
        f.setStoragePath(target.toString());
        f.setVersion(ver);
        f.setUploadedBy(u.id());
        files.save(f);
        act(b.getId(), u.id(), "Tải tệp lên", area + " · " + name + " (v" + ver + ")");
        if ("gdt3-gia".equals(area)) audit.log("PRICE", "Tải lên hồ sơ giá", b.getCode() + " · " + name, null);
        // HSMT: tu dong danh dau viec T1.1
        if ("gdt1".equals(area)) plan.complete(b.getId(), u.id(), "T1.1");
        return Maps.of("id", f.getId(), "fileName", name, "version", ver);
    }

    public record Download(Resource resource, String fileName, String contentType) {}

    public Download download(AuthUser u, String id, Long fileId) {
        Bid b = load(id);
        Ctx ac = access.ctx(u);
        BidFile f = files.findById(fileId).filter(x -> x.getBidId().equals(b.getId())).orElseThrow(() -> ApiException.notFound("Không tìm thấy tệp"));
        boolean sensitive = "gdt3-gia".equals(f.getArea()) || "gdt3-hq".equals(f.getArea());
        if (!ac.area(b, f.getArea()).atLeast(Level.VIEW)) {
            if (sensitive) audit.warn("PRICE", "Bị từ chối", b.getCode() + " · " + f.getFileName(), BidView.roleLabel(u.roleCode()) + " không có quyền tải hồ sơ giá");
            throw ApiException.forbidden("Giới hạn theo quyền");
        }
        if (sensitive) audit.log("PRICE", "Tải hồ sơ giá", b.getCode() + " · " + f.getFileName(), "Tải tệp về máy");
        return new Download(new FileSystemResource(f.getStoragePath()), f.getFileName(), f.getContentType());
    }

    // ============================ tien ich ============================
    static boolean blank(String s) { return s == null || s.isBlank(); }

    static String req(Map<String, Object> b, String k) {
        String v = Maps.str(b, k);
        if (v == null || v.isBlank()) throw ApiException.bad("Thiếu trường " + k);
        return v;
    }
}
