package vn.siam.bidding.task;

import org.springframework.web.bind.annotation.*;
import vn.siam.bidding.bid.Bid;
import vn.siam.bidding.bid.BidRepos.BidApprovalRepo;
import vn.siam.bidding.bid.BidRepos.BidRepo;
import vn.siam.bidding.bid.BidRepos.BidTaskRepo;
import vn.siam.bidding.bid.BidService;
import vn.siam.bidding.bid.BidTask;
import vn.siam.bidding.bid.BidView;
import vn.siam.bidding.bid.BidWorkflow;
import vn.siam.bidding.bid.BidApproval;
import vn.siam.bidding.common.ApiException;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.notification.NotificationService;
import vn.siam.bidding.security.AccessService;
import vn.siam.bidding.security.AccessService.Ctx;
import vn.siam.bidding.security.AccessService.Level;
import vn.siam.bidding.security.AuthUser;
import vn.siam.bidding.security.CurrentUser;

import java.time.LocalDate;
import java.util.*;
import java.util.stream.Collectors;

/** P02 Viec cua toi, P06 Phe duyet, thong bao */
@RestController
@RequestMapping("/api")
public class TaskController {
    private final BidService bids;
    private final BidWorkflow wf;
    private final BidRepo bidRepo;
    private final BidTaskRepo taskRepo;
    private final BidApprovalRepo approvals;
    private final PlanService plan;
    private final AccessService access;
    private final NotificationService notify;

    public TaskController(BidService bids, BidWorkflow wf, BidRepo bidRepo, BidTaskRepo taskRepo, BidApprovalRepo approvals,
                          PlanService plan, AccessService access, NotificationService notify) {
        this.bids = bids;
        this.wf = wf;
        this.bidRepo = bidRepo;
        this.taskRepo = taskRepo;
        this.approvals = approvals;
        this.plan = plan;
        this.access = access;
        this.notify = notify;
    }

    /** tab=turn: dang den luot toi (theo nguoi giu viec cua goi); tab=plan: moi viec duoc giao trong ke hoach */
    @GetMapping("/tasks/my")
    public Map<String, Object> my(@RequestParam(defaultValue = "turn") String tab) {
        AuthUser u = CurrentUser.get();
        Ctx ac = access.ctx(u);
        List<Bid> visible = bidRepo.findAll().stream().filter(ac::sees).toList();
        List<Map<String, Object>> rows = bids.rows(visible, ac);
        List<Map<String, Object>> turn = new ArrayList<>();
        for (Map<String, Object> r : rows) {
            if (!Boolean.TRUE.equals(r.get("active"))) continue;
            @SuppressWarnings("unchecked") Map<String, Object> v = (Map<String, Object>) r.get("view");
            Object hid = v.get("holderUserId");
            boolean mineTurn = hid != null ? u.id().equals(hid) : u.roleCode().equals(v.get("holderRole"));
            if (mineTurn) turn.add(Maps.of("type", "BID", "bid", r, "title", v.get("todo"), "zone", v.get("zone"), "dueDate", r.get("stageDue"), "flag", r.get("flag")));
        }
        turn.sort(Comparator.comparing(m -> Optional.ofNullable((LocalDate) m.get("dueDate")).orElse(LocalDate.MAX)));

        Map<Long, Bid> bidMap = visible.stream().collect(Collectors.toMap(Bid::getId, b -> b));
        Map<Long, String> names = plan.names();
        List<Map<String, Object>> planned = new ArrayList<>();
        Map<Long, Map<String, BidTask>> byBid = new HashMap<>();
        for (BidTask t : taskRepo.findByAssigneeIdAndStatusIn(u.id(), List.of("TODO", "DOING", "BLOCKED"))) {
            Bid b = bidMap.get(t.getBidId());
            if (b == null || !b.isActive()) continue;
            Map<String, BidTask> codes = byBid.computeIfAbsent(b.getId(), id -> {
                Map<String, BidTask> m = new HashMap<>();
                taskRepo.findByBidIdOrderBySortAsc(id).forEach(x -> m.put(x.getCode(), x));
                return m;
            });
            Map<String, Object> dto = plan.taskDto(t, codes, names);
            dto.put("bidCode", b.getCode());
            dto.put("bidName", b.getName());
            planned.add(dto);
        }
        planned.sort(Comparator.comparing(m -> Optional.ofNullable((LocalDate) m.get("dueDate")).orElse(LocalDate.MAX)));
        long late = planned.stream().filter(m -> String.valueOf(m.get("state")).startsWith("LATE")).count();
        long soon = planned.stream().filter(m -> m.get("dueDate") instanceof LocalDate d && !d.isBefore(LocalDate.now()) && !d.isAfter(LocalDate.now().plusDays(3))).count();
        long blocked = planned.stream().filter(m -> "BLOCKED".equals(m.get("state"))).count();
        return Maps.of("tab", tab, "turn", turn, "plan", planned,
                "counts", Maps.of("turn", turn.size(), "plan", planned.size(), "late", late, "soon", soon, "blocked", blocked));
    }

    // ============================ Phe duyet ============================
    @GetMapping("/approvals")
    public Map<String, Object> approvals() {
        AuthUser u = CurrentUser.get();
        access.require(u, "p-approvals", Level.VIEW);
        Ctx ac = access.ctx(u);
        List<BidApproval> pend = approvals.findByStatus("PENDING").stream().filter(a -> u.is(a.getApproverRole())).toList();
        Map<Long, Bid> bm = new HashMap<>();
        bidRepo.findAllById(pend.stream().map(BidApproval::getBidId).toList()).forEach(b -> bm.put(b.getId(), b));
        List<Bid> waitBids = pend.stream().map(a -> bm.get(a.getBidId())).filter(Objects::nonNull).filter(ac::sees).toList();
        List<Map<String, Object>> waiting = bids.rows(waitBids, ac).stream().map(r -> {
            BidApproval a = pend.stream().filter(x -> x.getBidId().equals(r.get("id"))).findFirst().orElseThrow();
            return Maps.of("approvalId", a.getId(), "level", a.getLevel(), "round", a.getRound(), "since", a.getActivatedAt(), "bid", r);
        }).toList();
        List<BidApproval> done = approvals.findByApproverIdAndStatusInOrderByActedAtDesc(u.id(), List.of("APPROVED", "RETURNED"));
        Map<Long, Bid> dm = new HashMap<>();
        bidRepo.findAllById(done.stream().map(BidApproval::getBidId).collect(Collectors.toSet())).forEach(b -> dm.put(b.getId(), b));
        List<Map<String, Object>> handled = done.stream().limit(100).filter(a -> dm.containsKey(a.getBidId())).map(a -> {
            Bid b = dm.get(a.getBidId());
            return Maps.of("approvalId", a.getId(), "level", a.getLevel(), "status", a.getStatus(), "comment", a.getComment(), "actedAt", a.getActedAt(),
                    "bidId", b.getId(), "bidCode", b.getCode(), "bidName", b.getName(), "stageName", BidView.STAGE_NAMES[b.getStage()]);
        }).toList();
        return Maps.of("waiting", waiting, "handled", handled);
    }

    /** Duyet nhanh tu man Phe duyet: decision = approve | return */
    @PostMapping("/approvals/{approvalId}/{decision}")
    public Map<String, Object> decide(@PathVariable Long approvalId, @PathVariable String decision, @RequestBody(required = false) Map<String, Object> b) {
        AuthUser u = CurrentUser.get();
        BidApproval a = approvals.findById(approvalId).orElseThrow(() -> ApiException.notFound("Không tìm thấy lượt duyệt"));
        if (!"PENDING".equals(a.getStatus())) throw ApiException.conflict("Lượt duyệt đã được xử lý");
        Bid bid = bidRepo.findById(a.getBidId()).orElseThrow();
        if (!Set.of("approve", "return").contains(decision)) throw ApiException.bad("Quyết định không hợp lệ");
        return wf.execute(u, bid.getCode(), decision, b == null ? Map.of() : b);
    }

    // ============================ Thong bao ============================
    @GetMapping("/notifications")
    public Map<String, Object> notifications() { return notify.list(CurrentUser.get().id()); }

    @PostMapping("/notifications/{id}/read")
    public Map<String, Object> read(@PathVariable Long id) {
        notify.markRead(CurrentUser.get().id(), id);
        return Maps.of("ok", true);
    }

    @PostMapping("/notifications/read-all")
    public Map<String, Object> readAll() {
        notify.markAll(CurrentUser.get().id());
        return Maps.of("ok", true);
    }
}
