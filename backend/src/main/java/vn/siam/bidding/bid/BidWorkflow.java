package vn.siam.bidding.bid;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.siam.bidding.catalog.ApprovalRule;
import vn.siam.bidding.catalog.CatalogRepos.ApprovalRuleRepo;
import vn.siam.bidding.common.ApiException;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.security.AccessService.Ctx;
import vn.siam.bidding.security.AccessService.Level;
import vn.siam.bidding.security.AuthUser;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.*;

/**
 * Luong nghiep vu goi thau GĐT1 -> GĐT5. Moi thao tac co dieu kien (trang thai + quyen khu + vai);
 * available() tra ve danh sach thao tac nguoi dung lam duoc ngay luc nay de app ve nut.
 */
@Service
public class BidWorkflow {
    private final BidService s;
    private final ApprovalRuleRepo rules;
    private final BidRepos.BidUnitCardRepo cards;
    private final BidRepos.BidPriceRepo prices;
    private final BidRepos.BidCostRepo costs;
    private final BidRepos.BidApprovalRepo approvals;
    private final BidRepos.BidPostStepRepo posts;
    private final vn.siam.bidding.task.PlanService plan;
    private final vn.siam.bidding.catalog.RefData ref;
    private final vn.siam.bidding.notification.NotificationService notify;
    private final vn.siam.bidding.audit.AuditService audit;
    private final vn.siam.bidding.security.AccessService access;
    private static final Map<Integer, String> LEVEL_ROLE = Map.of(2, "tb", 3, "gd", 4, "ct");

    public BidWorkflow(BidService s, ApprovalRuleRepo rules, BidRepos.BidUnitCardRepo cards, BidRepos.BidPriceRepo prices, BidRepos.BidCostRepo costs,
                       BidRepos.BidApprovalRepo approvals, BidRepos.BidPostStepRepo posts, vn.siam.bidding.task.PlanService plan,
                       vn.siam.bidding.catalog.RefData ref, vn.siam.bidding.notification.NotificationService notify,
                       vn.siam.bidding.audit.AuditService audit, vn.siam.bidding.security.AccessService access) {
        this.s = s;
        this.rules = rules;
        this.cards = cards;
        this.prices = prices;
        this.costs = costs;
        this.approvals = approvals;
        this.posts = posts;
        this.plan = plan;
        this.ref = ref;
        this.notify = notify;
        this.audit = audit;
        this.access = access;
    }

    /** Du lieu cua goi dung cho kiem tra dieu kien */
    private final class D {
        final Bid b;
        final Map<String, BidUnitCard> cards = new HashMap<>();
        final BidPrice price;
        final BidCost cost;
        final List<BidApproval> pending;
        final Map<String, BidPostStep> posts = new HashMap<>();

        D(Bid b) {
            this.b = b;
            BidWorkflow.this.cards.findByBidId(b.getId()).forEach(c -> cards.put(c.getUnit(), c));
            price = prices.findById(b.getId()).orElse(null);
            cost = costs.findById(b.getId()).orElse(null);
            pending = approvals.findByBidIdOrderByRoundAscLevelAsc(b.getId()).stream().filter(a -> "PENDING".equals(a.getStatus())).toList();
            BidWorkflow.this.posts.findByBidIdOrderByStepCodeAsc(b.getId()).forEach(p -> posts.put(p.getStepCode(), p));
        }

        String card(String unit) { return cards.containsKey(unit) ? cards.get(unit).getStatus() : "CHUA"; }

        BidView.PostStep nextPost() {
            return BidView.POST_STEPS.stream().filter(p -> !posts.containsKey(p.code()) || !"DONE".equals(posts.get(p.code()).getStatus()))
                    .findFirst().orElse(null);
        }
    }

    private record Act(String code, String label, String area, String param, String tone) {}

    // ============================ cac thao tac kha dung ============================
    public List<Map<String, Object>> available(AuthUser u, Bid b, Ctx ac) {
        D d = new D(b);
        List<Act> out = new ArrayList<>();
        for (Act a : candidates(d)) if (guard(a.code(), a.param(), u, d, ac) == null) out.add(a);
        return out.stream().map(a -> Maps.of("code", a.code(), "label", a.label(), "area", a.area(), "param", a.param(), "tone", a.tone())).toList();
    }

    private List<Act> candidates(D d) {
        List<Act> l = new ArrayList<>();
        l.add(new Act("hsmt-received", "Đã nhận HSMT, bắt đầu đánh giá", "gdt1", null, "primary"));
        l.add(new Act("screening", "Hoàn tất đánh giá sơ bộ", "gdt1", null, "primary"));
        l.add(new Act("decide", "Quyết định tham gia", "gdt1", null, "primary"));
        l.add(new Act("confirm-plan", "Xác nhận phân công và kế hoạch", "ke-hoach", null, "primary"));
        for (String u : BidView.UNITS) {
            String area = BidView.UNIT_AREA.get(u), n = BidView.UNIT_NAME.get(u);
            l.add(new Act("card-request", "Gửi yêu cầu cho " + n, area, u, "primary"));
            l.add(new Act("card-submit", "Gửi kết quả " + n, area, u, "primary"));
            l.add(new Act("card-lock", "Chốt kết quả " + n, area, u, "primary"));
            l.add(new Act("card-reopen", "Yêu cầu " + n + " làm lại", area, u, "secondary"));
        }
        l.add(new Act("to-gdt3", "Chuyển sang GĐT3", "gdt2-rnd", null, "primary"));
        l.add(new Act("price-lock", "Chốt bảng giá dự thầu", "gdt3-gia", null, "primary"));
        l.add(new Act("price-unlock", "Mở chốt bảng giá", "gdt3-gia", null, "secondary"));
        l.add(new Act("hq-submit", "Gửi hiệu quả kinh doanh để xác nhận", "gdt3-hq", null, "primary"));
        l.add(new Act("complete-dossier", "Đủ thành phần hồ sơ", "gdt3-nl", null, "primary"));
        l.add(new Act("confirm-hq", "Xác nhận hiệu quả kinh doanh", "gdt3-hq", null, "primary"));
        l.add(new Act("return-hq", "Trả lại hiệu quả kinh doanh", "gdt3-hq", null, "danger"));
        l.add(new Act("submit", "Trình duyệt HSDT", "gdt4", null, "primary"));
        l.add(new Act("approve", "Duyệt", "gdt4", null, "primary"));
        l.add(new Act("return", "Trả lại", "gdt4", null, "danger"));
        l.add(new Act("record-submission", "Ghi nhận đã nộp thầu", "gdt4", null, "primary"));
        l.add(new Act("record-result", "Ghi kết quả thầu", "gdt4", null, "primary"));
        l.add(new Act("analysis", "Ghi phân tích sau thầu", "gdt4", null, "primary"));
        BidView.PostStep next = d.nextPost();
        if (next != null) l.add(new Act("post-step", "Hoàn tất bước " + next.code() + " · " + next.name(), next.area(), next.code(), "primary"));
        l.add(new Act("close", "Đóng / hủy gói", "tongquan", null, "danger"));
        return l;
    }

    /** null = duoc phep; nguoc lai ly do */
    private String guard(String code, String param, AuthUser u, D d, Ctx ac) {
        Bid b = d.b;
        boolean dang = "DANG".equals(b.getStatus());
        String sub = b.getSubStatus();
        boolean bdt = ac.area(b, "tongquan").atLeast(Level.EDIT);       // Ban dau thau (NV, Truong BDT)
        switch (code) {
            case "hsmt-received":
                return dang && "g1-moi".equals(sub) && edit(ac, b, "gdt1") ? null : "Không áp dụng";
            case "screening":
                return dang && "g1-sobo".equals(sub) && edit(ac, b, "gdt1") ? null : "Không áp dụng";
            case "decide":
                return dang && "g1-quyet".equals(sub) && u.is("tb") && edit(ac, b, "gdt1") ? null : "Chỉ Trưởng Ban đấu thầu quyết định tham gia";
            case "confirm-plan":
                return b.isActive() && !b.isPlanConfirmed() && u.is("tb") && edit(ac, b, "ke-hoach") ? null : "Không áp dụng";
            case "card-request":
                return dang && b.getStage() == 2 && bdt && edit(ac, b, BidView.UNIT_AREA.get(param)) && "CHUA".equals(d.card(param)) ? null : "Không áp dụng";
            case "card-submit": {
                BidUnitCard c = d.cards.get(param);
                boolean who = c != null && (u.id().equals(c.getAssigneeId()) || u.is(param));
                return dang && b.getStage() == 2 && who && edit(ac, b, BidView.UNIT_AREA.get(param))
                        && ("DANG".equals(d.card(param)) || "CHO".equals(d.card(param))) ? null : "Không áp dụng";
            }
            case "card-lock":
                return dang && b.getStage() == 2 && bdt && edit(ac, b, BidView.UNIT_AREA.get(param)) && "CHO".equals(d.card(param)) ? null : "Không áp dụng";
            case "card-reopen":
                return dang && b.getStage() == 2 && bdt && edit(ac, b, BidView.UNIT_AREA.get(param))
                        && ("CHO".equals(d.card(param)) || "CHOT".equals(d.card(param))) ? null : "Không áp dụng";
            case "to-gdt3":
                return dang && b.getStage() == 2 && bdt && BidView.UNITS.stream().allMatch(x -> "CHOT".equals(d.card(x))) ? null : "Cần chốt đủ 3 thẻ";
            case "price-lock":
                return dang && (b.getStage() == 3 || "g4-tra".equals(sub)) && edit(ac, b, "gdt3-gia") && d.price != null && !d.price.isLocked()
                        && d.price.getTotal().signum() > 0 ? null : "Không áp dụng";
            case "price-unlock":
                return dang && ("g3-lap".equals(sub) || "g4-tra".equals(sub)) && edit(ac, b, "gdt3-gia") && d.price != null && d.price.isLocked() ? null : "Không áp dụng";
            case "hq-submit":
                return dang && (b.getStage() == 3 || "g4-tra".equals(sub)) && edit(ac, b, "gdt3-hq") && d.cost != null
                        && d.cost.getRows() != null && !d.cost.getRows().isEmpty() && "DANG".equals(d.cost.getStatus()) ? null : "Không áp dụng";
            case "complete-dossier":
                return dang && ("g3-lap".equals(sub) || "g4-tra".equals(sub)) && bdt && d.price != null && d.price.isLocked()
                        && d.cost != null && !"DANG".equals(d.cost.getStatus()) ? null : "Cần chốt bảng giá và gửi hiệu quả kinh doanh";
            case "confirm-hq":
            case "return-hq":
                return dang && "g3-hq".equals(sub) && u.is("tb") && edit(ac, b, "gdt3-hq") ? null : "Chỉ Trưởng Ban đấu thầu xác nhận";
            case "submit":
                return dang && "g3-du".equals(sub) && bdt && edit(ac, b, "gdt4") ? null : "Không áp dụng";
            case "approve":
            case "return": {
                BidApproval p = d.pending.isEmpty() ? null : d.pending.get(0);
                return dang && sub.startsWith("g4-c") && p != null && u.is(p.getApproverRole()) && edit(ac, b, "gdt4") ? null : "Chưa tới lượt bạn duyệt";
            }
            case "record-submission":
                return dang && "g4-nop".equals(sub) && bdt && edit(ac, b, "gdt4") ? null : "Không áp dụng";
            case "record-result":
                return dang && "g4-danop".equals(sub) && bdt && edit(ac, b, "gdt4") ? null : "Không áp dụng";
            case "analysis":
                return "TRUOT".equals(b.getStatus()) && "truot-cho".equals(sub) && bdt && edit(ac, b, "gdt4") ? null : "Không áp dụng";
            case "post-step": {
                BidView.PostStep n = d.nextPost();
                if (!"TRUNG".equals(b.getStatus()) || n == null || !n.code().equals(param)) return "Không áp dụng";
                if ("5.8".equals(param) && !u.is("tb")) return "Trưởng Ban đấu thầu đánh giá sau thầu";
                return edit(ac, b, n.area()) ? null : "Giới hạn theo quyền";
            }
            case "close":
                return dang && u.is("tb") && bdt && b.getStage() <= 4 ? null : "Chỉ Trưởng Ban đấu thầu đóng gói";
            default:
                return "Thao tác không tồn tại";
        }
    }

    private static boolean edit(Ctx ac, Bid b, String area) { return ac.area(b, area).atLeast(Level.EDIT); }

    // ============================ thuc hien ============================
    @Transactional
    public Map<String, Object> execute(AuthUser u, String id, String code, Map<String, Object> body) {
        Bid b = s.load(id);
        Ctx ac = access.ctx(u);
        ac.requireSees(b);
        D d = new D(b);
        String param = Maps.str(body, "unit") != null ? Maps.str(body, "unit") : Maps.str(body, "step");
        String why = guard(code, param, u, d, ac);
        if (why != null) throw ApiException.forbidden(why);
        Long me = u.id();
        switch (code) {
            case "hsmt-received" -> {
                s.setStage(b, 1, "g1-sobo");
                plan.complete(b.getId(), me, "T1.1");
                s.act(b.getId(), me, "Đã nhận HSMT", Maps.str(body, "note"));
            }
            case "screening" -> screening(u, b, body);
            case "decide" -> decide(u, b, d, body);
            case "confirm-plan" -> {
                b.setPlanConfirmed(true);
                plan.complete(b.getId(), me, "T0.1");
                s.act(b.getId(), me, "Xác nhận phân công và kế hoạch", null);
                notify.notifyUser(b.getOwnerId(), b.getCode() + " · Trưởng ban đã xác nhận phân công", null, s.link(b, "ke-hoach"), "success");
            }
            case "card-request" -> cardRequest(u, b, d, param, body);
            case "card-submit" -> cardSubmit(u, b, d, param, body);
            case "card-lock" -> {
                BidUnitCard c = d.cards.get(param);
                c.setStatus("CHOT");
                c.setLockedAt(OffsetDateTime.now());
                c.setLockedBy(me);
                plan.complete(b.getId(), me, taskCodes(param, "lock"));
                s.act(b.getId(), me, "Chốt kết quả " + BidView.UNIT_NAME.get(param), null);
                notify.notifyUser(c.getAssigneeId(), b.getCode() + " · Đã chốt kết quả " + BidView.UNIT_NAME.get(param), null, s.link(b, BidView.UNIT_AREA.get(param)), "success");
            }
            case "card-reopen" -> {
                BidUnitCard c = d.cards.get(param);
                c.setStatus("DANG");
                c.setLockedAt(null);
                c.setLockedBy(null);
                c.setNote(Maps.str(body, "note"));
                plan.reopen(b.getId(), taskCodes(param, "lock"));
                s.act(b.getId(), me, "Yêu cầu " + BidView.UNIT_NAME.get(param) + " làm lại", Maps.str(body, "note"));
                notify.notifyUser(c.getAssigneeId(), b.getCode() + " · Yêu cầu làm lại", Maps.str(body, "note"), s.link(b, BidView.UNIT_AREA.get(param)), "warning");
            }
            case "to-gdt3" -> {
                s.setStage(b, 3, "g3-lap");
                plan.complete(b.getId(), me, "T2.4");
                s.act(b.getId(), me, "Chuyển sang GĐT3 · Lập HSDT", null);
                notify.notifyRole("mh", b.getCode() + " · BOM đã chốt, có thể lập PR", b.getName(), "/pr", "info");
            }
            case "price-lock" -> {
                d.price.setLocked(true);
                plan.complete(b.getId(), me, "T3.3a");
                s.act(b.getId(), me, "Chốt bảng giá dự thầu", "Phiên bản " + d.price.getVersion());
                audit.log("PRICE", "Chốt hồ sơ giá", b.getCode() + " · v" + d.price.getVersion(), null);
            }
            case "price-unlock" -> {
                d.price.setLocked(false);
                plan.reopen(b.getId(), "T3.3a");
                s.act(b.getId(), me, "Mở chốt bảng giá", Maps.str(body, "note"));
            }
            case "hq-submit" -> {
                d.cost.setStatus("CHO");
                d.cost.setPriceVersion(d.price == null ? null : d.price.getVersion());
                if (body.containsKey("explanation")) d.cost.setExplanation(Maps.str(body, "explanation"));
                plan.complete(b.getId(), me, "T3.4");
                s.act(b.getId(), me, "Gửi hiệu quả kinh doanh", null);
            }
            case "complete-dossier" -> {
                boolean confirmed = "XACNHAN".equals(d.cost.getStatus()) && Objects.equals(d.cost.getPriceVersion(), d.price.getVersion());
                if ("g4-tra".equals(b.getSubStatus())) s.setStage(b, 3, confirmed ? "g3-du" : "g3-hq");
                else s.setStage(b, 3, confirmed ? "g3-du" : "g3-hq");
                plan.complete(b.getId(), me, "T3.1a", "T3.1b", "T3.1c", "T3.1d", "T3.2a", "T3.2b", "T3.2c", "T3.3b");
                s.act(b.getId(), me, "Đủ thành phần hồ sơ dự thầu", null);
                if (!confirmed) notify.notify(ref.usersOfRole("tb"), b.getCode() + " · Chờ xác nhận hiệu quả kinh doanh", null, s.link(b, "gdt3-hq"), "warning");
            }
            case "confirm-hq" -> {
                HqCalc.Result r = HqCalc.calc(d.price == null ? b.getEstValue() : d.price.getTotal(), d.cost == null ? List.of() : d.cost.getRows(),
                        ref.hqMin(), ref.hqBuf());
                String expl = Maps.str(body, "explanation");
                if ("DUOI".equals(r.level()) && BidService.blank(expl) && (d.cost == null || BidService.blank(d.cost.getExplanation())))
                    throw ApiException.bad("Biên " + r.margin() + "% dưới ngưỡng " + ref.hqMin() + "%: cần ghi giải trình");
                if (d.cost == null) throw ApiException.bad("Chưa lập hiệu quả kinh doanh");
                d.cost.setStatus("XACNHAN");
                d.cost.setPriceVersion(d.price == null ? null : d.price.getVersion());
                if (!BidService.blank(expl)) d.cost.setExplanation(expl);
                d.cost.setConfirmedBy(me);
                d.cost.setConfirmedAt(OffsetDateTime.now());
                s.setStage(b, 3, "g3-du");
                plan.complete(b.getId(), me, "T3.4", "T3.5");
                s.act(b.getId(), me, "Xác nhận hiệu quả kinh doanh", "Biên " + r.margin() + "% · " + r.levelLabel());
                notify.notifyUser(b.getOwnerId(), b.getCode() + " · Đã xác nhận hiệu quả, có thể trình duyệt", null, s.link(b, "gdt4"), "success");
            }
            case "return-hq" -> {
                d.cost.setStatus("DANG");
                s.setStage(b, 3, "g3-lap");
                plan.reopen(b.getId(), "T3.4");
                s.act(b.getId(), me, "Trả lại hiệu quả kinh doanh", Maps.str(body, "note"));
                notify.notifyUser(b.getOwnerId(), b.getCode() + " · Hiệu quả kinh doanh bị trả lại", Maps.str(body, "note"), s.link(b, "gdt3-hq"), "danger");
            }
            case "submit" -> submit(u, b, d);
            case "approve" -> approve(u, b, d.pending.get(0), Maps.str(body, "comment"));
            case "return" -> giveBack(u, b, d.pending.get(0), Maps.str(body, "comment"));
            case "record-submission" -> {
                Map<String, Object> r = new LinkedHashMap<>();
                r.put("submittedAt", Optional.ofNullable(Maps.str(body, "submittedAt")).orElse(LocalDate.now().toString()));
                r.put("channel", Maps.str(body, "channel"));
                r.put("note", Maps.str(body, "note"));
                b.setResult(r);
                s.setStage(b, 4, "g4-danop");
                b.setStageDue(LocalDate.now().plusDays(30));
                plan.complete(b.getId(), me, "T4.4");
                s.act(b.getId(), me, "Đã nộp thầu", Maps.str(body, "channel"));
            }
            case "record-result" -> recordResult(u, b, body);
            case "analysis" -> {
                Map<String, Object> a = new LinkedHashMap<>();
                a.put("reasonCode", Maps.str(body, "reasonCode"));
                a.put("reason", ref.name("REASON", Maps.str(body, "reasonCode")));
                a.put("rivalName", Maps.str(body, "rivalName"));
                a.put("rivalPrice", Maps.dec(body.get("rivalPrice")));
                a.put("techScore", Maps.str(body, "techScore"));
                a.put("lessons", Maps.str(body, "lessons"));
                b.setAnalysis(a);
                b.setReason(String.valueOf(a.get("reason")));
                b.setSubStatus("truot");
                s.closeStageLog(b);
                s.act(b.getId(), me, "Ghi phân tích sau thầu", String.valueOf(a.get("reason")));
            }
            case "post-step" -> postStep(u, b, d, param, body);
            case "close" -> {
                String reason = Optional.ofNullable(ref.name("REASON", Maps.str(body, "reasonCode"))).orElse(Maps.str(body, "note"));
                if (BidService.blank(reason)) throw ApiException.bad("Cần lý do đóng gói");
                b.setStatus("DONG");
                b.setSubStatus("dong");
                b.setReason(reason + (BidService.blank(Maps.str(body, "note")) ? "" : " · " + Maps.str(body, "note")));
                s.closeStageLog(b);
                s.act(b.getId(), me, "Đóng gói thầu", b.getReason());
                s.notifyOwner(b, "Gói đã đóng", b.getReason(), "info");
            }
            default -> throw ApiException.bad("Thao tác không tồn tại");
        }
        b.setUpdatedAt(OffsetDateTime.now());
        return s.detail(u, b.getCode());
    }

    // ---------------- GĐT1 ----------------
    private void screening(AuthUser u, Bid b, Map<String, Object> body) {
        Map<String, Object> cfg = ref.setting("screening");
        @SuppressWarnings("unchecked") List<Map<String, Object>> items = (List<Map<String, Object>>) cfg.getOrDefault("items", List.of());
        @SuppressWarnings("unchecked") Map<String, Object> ans = (Map<String, Object>) body.getOrDefault("answers", Map.of());
        int score = 0;
        List<String> mustFail = new ArrayList<>();
        for (Map<String, Object> it : items) {
            boolean ok = Maps.bool(ans, String.valueOf(it.get("id")));
            if (ok) score += ((Number) it.get("w")).intValue();
            else if (Boolean.TRUE.equals(it.get("must"))) mustFail.add(String.valueOf(it.get("text")));
        }
        int pass = ((Number) cfg.getOrDefault("pass", 70)).intValue(), drop = ((Number) cfg.getOrDefault("drop", 40)).intValue();
        String rec = !mustFail.isEmpty() || score < drop ? "Không nên tham gia" : score >= pass ? "Nên tham gia" : "Cân nhắc";
        b.setScreening(Maps.of("answers", ans, "score", score, "pass", pass, "drop", drop, "mustFail", mustFail, "recommend", rec,
                "legal", Maps.str(body, "legal"), "note", Maps.str(body, "note"), "warrantyMonths", body.get("warrantyMonths"),
                "by", u.fullName(), "at", OffsetDateTime.now().toString()));
        s.setStage(b, 1, "g1-quyet");
        plan.complete(b.getId(), u.id(), "T1.2", "T1.3", "T1.4");
        s.act(b.getId(), u.id(), "Hoàn tất đánh giá sơ bộ", "Điểm " + score + " · " + rec);
        notify.notify(ref.usersOfRole("tb"), b.getCode() + " · Chờ bạn quyết định tham gia", "Điểm sơ bộ " + score + " · " + rec, s.link(b, "gdt1"), "warning");
    }

    private void decide(AuthUser u, Bid b, D d, Map<String, Object> body) {
        boolean yes = Maps.bool(body, "participate");
        plan.complete(b.getId(), u.id(), "T1.5");
        if (yes) {
            s.setStage(b, 2, "g2");
            for (String unit : BidView.UNITS) {
                if (d.cards.containsKey(unit)) continue;
                BidUnitCard c = new BidUnitCard();
                c.setBidId(b.getId());
                c.setUnit(unit);
                c.setAssigneeId(ref.firstUserOfRole(unit, null));
                cards.save(c);
            }
            s.act(b.getId(), u.id(), "Quyết định tham gia", Maps.str(body, "note"));
            s.notifyOwner(b, "Trưởng ban quyết định tham gia", "Bắt đầu bóc tách GĐT2", "success");
        } else {
            String reason = Optional.ofNullable(ref.name("REASON", Maps.str(body, "reasonCode"))).orElse("Không tham gia");
            b.setStatus("DONG");
            b.setSubStatus("dong");
            b.setReason(reason + (BidService.blank(Maps.str(body, "note")) ? "" : " · " + Maps.str(body, "note")));
            s.closeStageLog(b);
            s.act(b.getId(), u.id(), "Quyết định không tham gia", b.getReason());
            s.notifyOwner(b, "Trưởng ban quyết định không tham gia", b.getReason(), "info");
        }
    }

    // ---------------- GĐT2 ----------------
    private static String[] taskCodes(String unit, String step) {
        return switch (unit + ":" + step) {
            case "rd:request" -> new String[]{"T2.1a"};
            case "rd:submit" -> new String[]{"T2.1b", "T2.1c"};
            case "rd:lock" -> new String[]{"T2.1d"};
            case "nm:request" -> new String[]{"T2.2a"};
            case "nm:submit" -> new String[]{"T2.2b"};
            case "nm:lock" -> new String[]{"T2.2c"};
            case "vt:request" -> new String[]{"T2.3a"};
            case "vt:submit" -> new String[]{"T2.3b"};
            case "vt:lock" -> new String[]{"T2.3c"};
            default -> new String[0];
        };
    }

    private void cardRequest(AuthUser u, Bid b, D d, String unit, Map<String, Object> body) {
        BidUnitCard c = d.cards.get(unit);
        if (c == null) {
            c = new BidUnitCard();
            c.setBidId(b.getId());
            c.setUnit(unit);
        }
        Long assignee = Maps.lng(body, "assigneeId");
        if (assignee == null) assignee = c.getAssigneeId() != null ? c.getAssigneeId() : ref.firstUserOfRole(unit, null);
        if (assignee != null && !unit.equals(ref.roleCodeOf(assignee))) throw ApiException.bad("Người nhận phải thuộc vai " + BidView.UNIT_NAME.get(unit));
        c.setAssigneeId(assignee);
        c.setStatus("DANG");
        c.setRequestedAt(OffsetDateTime.now());
        c.setRequestedBy(u.id());
        String due = Maps.str(body, "dueDate");
        c.setDueDate(BidService.blank(due) ? LocalDate.now().plusDays(ref.sla("gdt2", 5)) : LocalDate.parse(due));
        c.setNote(Maps.str(body, "note"));
        cards.save(c);
        plan.reassignRole(b.getId(), unit, assignee);
        plan.complete(b.getId(), u.id(), taskCodes(unit, "request"));
        s.act(b.getId(), u.id(), "Gửi yêu cầu " + BidView.UNIT_NAME.get(unit), "Hạn " + c.getDueDate());
        notify.notifyUser(assignee, b.getCode() + " · Yêu cầu " + BidView.UNIT_NAME.get(unit) + " mới", "Hạn " + c.getDueDate() + ". " + Optional.ofNullable(c.getNote()).orElse(""),
                s.link(b, BidView.UNIT_AREA.get(unit)), "info");
    }

    private void cardSubmit(AuthUser u, Bid b, D d, String unit, Map<String, Object> body) {
        BidUnitCard c = d.cards.get(unit);
        @SuppressWarnings("unchecked") Map<String, Object> result = (Map<String, Object>) body.get("result");
        if (result == null || result.isEmpty()) throw ApiException.bad("Cần nhập kết quả");
        // Nha may: cong suat x so ngay phai du so luong (CR-001 muc 8.2)
        if ("nm".equals(unit) && b.getQuantity() != null) {
            BigDecimal cap = Maps.dec(result.get("capacityPerDay")), days = Maps.dec(result.get("productionDays"));
            if (cap == null || days == null) throw ApiException.bad("Cần công suất (lồng/ngày) và số ngày sản xuất");
            if (cap.multiply(days).compareTo(BigDecimal.valueOf(b.getQuantity())) < 0)
                throw ApiException.bad("Công suất × số ngày chưa đủ số lượng " + b.getQuantity());
        }
        c.setResult(result);
        c.setStatus("CHO");
        c.setSentAt(OffsetDateTime.now());
        plan.complete(b.getId(), u.id(), taskCodes(unit, "submit"));
        s.act(b.getId(), u.id(), BidView.UNIT_NAME.get(unit) + " gửi kết quả", null);
        s.notifyOwner(b, BidView.UNIT_NAME.get(unit) + " đã gửi kết quả", "Chờ bạn chốt", "warning");
    }

    // ---------------- GĐT3 -> GĐT4: trinh duyet ----------------
    public ApprovalRule ruleFor(Bid b, BigDecimal value) {
        List<ApprovalRule> rs = rules.findAllByOrderBySortAsc();
        return rs.stream().filter(r -> r.getMethodCode() != null && r.getMethodCode().equals(b.getMethodCode())).findFirst()
                .or(() -> rs.stream().filter(r -> r.getMethodCode() == null)
                        .filter(r -> value.compareTo(r.getMinValue()) >= 0 && (r.getMaxValue() == null || value.compareTo(r.getMaxValue()) < 0)).findFirst())
                .orElseThrow(() -> ApiException.bad("Chưa cấu hình chuỗi duyệt cho giá trị này"));
    }

    private void submit(AuthUser u, Bid b, D d) {
        BigDecimal value = d.price != null ? d.price.getTotal() : b.getEstValue();
        ApprovalRule r = ruleFor(b, value);
        int round = approvals.maxRound(b.getId()) + 1;
        List<Integer> levels = new ArrayList<>();
        if (r.isNeedL2()) levels.add(2);
        if (r.isNeedL3()) levels.add(3);
        if (r.isNeedL4()) levels.add(4);
        if (levels.isEmpty()) throw ApiException.bad("Quy tắc duyệt không có cấp nào");
        BidApproval first = null;
        for (int lv : List.of(2, 3, 4)) {
            if (!levels.contains(lv)) {
                plan.skip(b.getId(), "T4." + (lv - 1));
                continue;
            }
            BidApproval a = new BidApproval();
            a.setBidId(b.getId());
            a.setRound(round);
            a.setLevel(lv);
            a.setApproverRole(LEVEL_ROLE.get(lv));
            a.setStatus(first == null ? "PENDING" : "WAITING");
            if (first == null) { a.setActivatedAt(OffsetDateTime.now()); first = a; }
            approvals.save(a);
        }
        s.setStage(b, 4, "g4-c" + first.getLevel());
        plan.complete(b.getId(), u.id(), "T3.6");
        s.act(b.getId(), u.id(), "Trình duyệt HSDT (vòng " + round + ")", r.getLabel());
        notify.notify(ref.usersOfRole(first.getApproverRole()), b.getCode() + " · Chờ bạn duyệt cấp " + first.getLevel(), b.getName(), s.link(b, "gdt4"), "warning");
    }

    @Transactional
    public void approve(AuthUser u, Bid b, BidApproval a, String comment) {
        a.setStatus("APPROVED");
        a.setApproverId(u.id());
        a.setComment(comment);
        a.setActedAt(OffsetDateTime.now());
        plan.complete(b.getId(), u.id(), "T4." + (a.getLevel() - 1));
        BidApproval next = approvals.findByBidIdOrderByRoundAscLevelAsc(b.getId()).stream()
                .filter(x -> x.getRound() == a.getRound() && "WAITING".equals(x.getStatus())).findFirst().orElse(null);
        s.act(b.getId(), u.id(), "Duyệt cấp " + a.getLevel(), comment);
        audit.log("SYS", "Duyệt hồ sơ", b.getCode(), "Duyệt cấp " + a.getLevel());
        if (next != null) {
            next.setStatus("PENDING");
            next.setActivatedAt(OffsetDateTime.now());
            b.setSubStatus("g4-c" + next.getLevel());
            notify.notify(ref.usersOfRole(next.getApproverRole()), b.getCode() + " · Chờ bạn duyệt cấp " + next.getLevel(), b.getName(), s.link(b, "gdt4"), "warning");
        } else {
            b.setSubStatus("g4-nop");
            s.notifyOwner(b, "Đã duyệt đủ, chờ nộp thầu", null, "success");
        }
    }

    @Transactional
    public void giveBack(AuthUser u, Bid b, BidApproval a, String comment) {
        if (BidService.blank(comment)) throw ApiException.bad("Cần ghi ý kiến khi trả lại");
        a.setStatus("RETURNED");
        a.setApproverId(u.id());
        a.setComment(comment);
        a.setActedAt(OffsetDateTime.now());
        approvals.findByBidIdOrderByRoundAscLevelAsc(b.getId()).stream()
                .filter(x -> x.getRound() == a.getRound() && "WAITING".equals(x.getStatus())).forEach(x -> x.setStatus("SKIPPED"));
        b.setSubStatus("g4-tra");
        costs.findById(b.getId()).ifPresent(c -> c.setStatus("CHO"));
        plan.reopen(b.getId(), "T3.5", "T3.6");
        s.act(b.getId(), u.id(), "Trả lại ở cấp " + a.getLevel(), comment);
        audit.log("SYS", "Trả lại hồ sơ", b.getCode(), "Cấp " + a.getLevel() + ": " + comment);
        s.notifyOwner(b, "Hồ sơ bị trả lại ở cấp " + a.getLevel(), comment, "danger");
    }

    // ---------------- ket qua ----------------
    private void recordResult(AuthUser u, Bid b, Map<String, Object> body) {
        boolean win = Maps.bool(body, "win");
        Map<String, Object> r = new LinkedHashMap<>(Optional.ofNullable(b.getResult()).orElse(Map.of()));
        r.put("win", win);
        r.put("resultDate", Optional.ofNullable(Maps.str(body, "resultDate")).orElse(LocalDate.now().toString()));
        r.put("winPrice", Maps.dec(body.get("winPrice")));
        r.put("note", Maps.str(body, "note"));
        b.setResult(r);
        plan.complete(b.getId(), u.id(), "T4.5");
        if (win) {
            b.setStatus("TRUNG");
            s.setStage(b, 5, "g5-tt");
            BidPostStep p = new BidPostStep();
            p.setBidId(b.getId());
            p.setStepCode("5.1");
            p.setStatus("DONE");
            p.setData(Maps.of("resultDate", r.get("resultDate"), "winPrice", r.get("winPrice")));
            p.setDoneBy(u.id());
            p.setDoneAt(OffsetDateTime.now());
            posts.save(p);
            s.act(b.getId(), u.id(), "Ghi kết quả: Trúng thầu", null);
            notify.notify(ref.usersOfRole("tb"), b.getCode() + " · Trúng thầu", b.getName(), s.link(b, "gdt5-hd"), "success");
            notify.notify(ref.usersOfRole("gd"), b.getCode() + " · Trúng thầu", b.getName(), s.link(b, "gdt5-hd"), "success");
        } else {
            b.setStatus("TRUOT");
            b.setSubStatus("truot-cho");
            b.setStageDue(LocalDate.now().plusDays(7));
            s.act(b.getId(), u.id(), "Ghi kết quả: Không trúng", Maps.str(body, "note"));
            notify.notify(ref.usersOfRole("tb"), b.getCode() + " · Không trúng thầu", "Cần phân tích sau thầu", s.link(b, "gdt4"), "warning");
        }
    }

    // ---------------- GĐT5 sau thau ----------------
    private void postStep(AuthUser u, Bid b, D d, String step, Map<String, Object> body) {
        BidView.PostStep def = BidView.POST_STEPS.stream().filter(p -> p.code().equals(step)).findFirst().orElseThrow();
        BidPostStep p = d.posts.get(step);
        if (p == null) {
            p = new BidPostStep();
            p.setBidId(b.getId());
            p.setStepCode(step);
        }
        @SuppressWarnings("unchecked") Map<String, Object> data = (Map<String, Object>) body.getOrDefault("data", Map.of());
        p.setData(data);
        p.setStatus("DONE");
        p.setDoneBy(u.id());
        p.setDoneAt(OffsetDateTime.now());
        posts.save(p);
        b.setSubStatus(def.nextSub());
        b.setStageDue("g5-xong".equals(def.nextSub()) ? null : LocalDate.now().plusDays(ref.sla("gdt5", 14)));
        if ("g5-xong".equals(def.nextSub())) s.closeStageLog(b);
        s.act(b.getId(), u.id(), "Hoàn tất bước " + step + " · " + def.name(), null);
        if ("5.7".equals(step)) notify.notify(ref.usersOfRole("tb"), b.getCode() + " · Chờ đánh giá sau thầu", null, s.link(b, "gdt5-dg"), "warning");
        if ("5.3".equals(step)) {
            notify.notify(ref.usersOfRole("nm"), b.getCode() + " · Yêu cầu lịch sản xuất", b.getName(), s.link(b, "gdt5-sx"), "info");
            notify.notify(ref.usersOfRole("vt"), b.getCode() + " · Yêu cầu kế hoạch giao hàng", b.getName(), s.link(b, "gdt5-gh"), "info");
        }
    }
}
