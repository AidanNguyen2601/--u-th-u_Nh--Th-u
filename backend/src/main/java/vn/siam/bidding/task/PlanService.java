package vn.siam.bidding.task;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.siam.bidding.bid.Bid;
import vn.siam.bidding.bid.BidRepos.BidTaskRepo;
import vn.siam.bidding.bid.BidTask;
import vn.siam.bidding.catalog.CatalogRepos.PlanTemplateRepo;
import vn.siam.bidding.catalog.PlanTemplate;
import vn.siam.bidding.catalog.RefData;
import vn.siam.bidding.common.Maps;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.temporal.ChronoUnit;
import java.util.*;

/** Ke hoach va phan cong (CR-002): sinh viec tu mau theo SLA, tu dong danh dau xong theo thao tac nghiep vu. */
@Service
public class PlanService {
    private final BidTaskRepo tasks;
    private final PlanTemplateRepo tpl;
    private final RefData ref;

    public PlanService(BidTaskRepo tasks, PlanTemplateRepo tpl, RefData ref) {
        this.tasks = tasks;
        this.tpl = tpl;
        this.ref = ref;
    }

    /** Ngay ket thuc giai doan tinh lui tu han nop theo SLA. stage 0..4 */
    public LocalDate stageEnd(LocalDate deadline, int stage) {
        if (deadline == null) return null;
        LocalDate end4 = deadline;
        LocalDate end3 = end4.minusDays(ref.sla("gdt4", 3));
        LocalDate end2 = end3.minusDays(ref.sla("gdt3", 7));
        LocalDate end1 = end2.minusDays(ref.sla("gdt2", 5));
        LocalDate end0 = end1.minusDays(ref.sla("gdt1", 3));
        return switch (stage) {
            case 0 -> end0;
            case 1 -> end1;
            case 2 -> end2;
            case 3 -> end3;
            default -> end4;
        };
    }

    /** Sinh viec cho goi moi. overrides: { code: {assigneeId, dueDate, skip} } tu buoc 2 "Phan cong va ke hoach" */
    @Transactional
    public List<BidTask> generate(Bid b, Map<String, Map<String, Object>> overrides) {
        List<BidTask> out = new ArrayList<>();
        Map<String, Long> roleUser = new HashMap<>();
        for (PlanTemplate t : tpl.findByActiveTrueOrderBySortAsc()) {
            BidTask k = new BidTask();
            k.setBidId(b.getId());
            k.setCode(t.getCode());
            k.setParentCode(t.getParentCode());
            k.setName(t.getName());
            k.setStage(t.getStage());
            k.setArea(t.getArea());
            k.setRoleCode(t.getRoleCode());
            k.setRequired(t.isRequired());
            k.setDependsOn(t.getDependsOn());
            k.setSort(t.getSort());
            if (t.getStage() <= 4 && t.getOffsetDays() != null) {
                LocalDate end = stageEnd(b.getSubmitDeadline(), t.getStage());
                k.setDueDate(end == null ? null : end.minusDays(t.getOffsetDays()));
            }
            k.setAssigneeId(defaultAssignee(b, t.getRoleCode(), roleUser));
            Map<String, Object> o = overrides == null ? null : overrides.get(t.getCode());
            if (o != null) {
                if (o.containsKey("assigneeId")) k.setAssigneeId(Maps.lng(o, "assigneeId"));
                if (Maps.str(o, "dueDate") != null && !Maps.str(o, "dueDate").isBlank()) k.setDueDate(LocalDate.parse(Maps.str(o, "dueDate")));
                if (Maps.bool(o, "skip") && !t.isRequired()) k.setStatus("SKIPPED");
            }
            out.add(tasks.save(k));
        }
        return out;
    }

    private Long defaultAssignee(Bid b, String role, Map<String, Long> cache) {
        if ("nv".equals(role)) return b.getOwnerId();
        return cache.computeIfAbsent(role, r -> ref.firstUserOfRole(r, "tb".equals(r) ? b.getDepartmentId() : null));
    }

    /** Ban xem truoc cho buoc 2 khi tao goi (chua luu) */
    public List<Map<String, Object>> preview(LocalDate deadline, Long ownerId, Long deptId) {
        Map<String, Long> cache = new HashMap<>();
        Bid fake = new Bid();
        fake.setOwnerId(ownerId);
        fake.setDepartmentId(deptId);
        fake.setSubmitDeadline(deadline);
        Map<Long, String> names = names();
        List<Map<String, Object>> out = new ArrayList<>();
        for (PlanTemplate t : tpl.findByActiveTrueOrderBySortAsc()) {
            LocalDate due = t.getStage() <= 4 && t.getOffsetDays() != null && deadline != null ? stageEnd(deadline, t.getStage()).minusDays(t.getOffsetDays()) : null;
            Long a = defaultAssignee(fake, t.getRoleCode(), cache);
            out.add(Maps.of("code", t.getCode(), "parentCode", t.getParentCode(), "name", t.getName(), "stage", t.getStage(),
                    "roleCode", t.getRoleCode(), "assigneeId", a, "assigneeName", names.get(a), "dueDate", due, "required", t.isRequired()));
        }
        int need = ref.sla("gdt1", 3) + ref.sla("gdt2", 5) + ref.sla("gdt3", 7) + ref.sla("gdt4", 3);
        return out.isEmpty() ? out : withBudget(out, deadline, need);
    }

    private List<Map<String, Object>> withBudget(List<Map<String, Object>> rows, LocalDate deadline, int need) {
        if (deadline == null) return rows;
        long budget = ChronoUnit.DAYS.between(LocalDate.now(), deadline);
        rows.get(0).put("_budgetDays", budget);
        rows.get(0).put("_needDays", need);
        return rows;
    }

    @Transactional
    public void complete(Long bidId, Long userId, String... codes) { setStatus(bidId, userId, "DONE", codes); }

    @Transactional
    public void skip(Long bidId, String... codes) { setStatus(bidId, null, "SKIPPED", codes); }

    @Transactional
    public void reopen(Long bidId, String... codes) {
        for (BidTask t : tasks.findByBidIdAndCodeIn(bidId, Arrays.asList(codes))) {
            t.setStatus("TODO");
            t.setDoneAt(null);
            t.setDoneBy(null);
        }
    }

    private void setStatus(Long bidId, Long userId, String status, String... codes) {
        for (BidTask t : tasks.findByBidIdAndCodeIn(bidId, Arrays.asList(codes))) {
            if (!t.isOpen()) continue;
            t.setStatus(status);
            t.setDoneAt(OffsetDateTime.now());
            t.setDoneBy(userId);
        }
    }

    /** Giao lai cac viec dang mo cua mot vai trong goi cho nguoi cu the */
    @Transactional
    public void reassignRole(Long bidId, String role, Long userId) {
        if (userId == null) return;
        tasks.findByBidIdAndRoleCode(bidId, role).stream().filter(BidTask::isOpen).forEach(t -> t.setAssigneeId(userId));
    }

    @Transactional
    public void reassignOwner(Long bidId, Long ownerId) { reassignRole(bidId, "nv", ownerId); }

    public Map<Long, String> names() {
        Map<Long, String> m = new HashMap<>();
        ref.userMap().forEach((id, u) -> m.put(id, u.getFullName()));
        return m;
    }

    /** Trang thai hien thi cua mot viec: DONE / SKIPPED / BLOCKED / LATE / READY / WAITING */
    public String state(BidTask t, Map<String, BidTask> byCode) {
        if ("DONE".equals(t.getStatus()) || "SKIPPED".equals(t.getStatus()) || "BLOCKED".equals(t.getStatus())) return t.getStatus();
        boolean ready = t.getDependsOn() == null || t.getDependsOn().isBlank() || Arrays.stream(t.getDependsOn().split(","))
                .map(String::trim).map(byCode::get).allMatch(d -> d == null || !d.isOpen());
        if (t.getDueDate() != null && t.getDueDate().isBefore(LocalDate.now())) return ready ? "LATE" : "LATE_WAITING";
        return ready ? "READY" : "WAITING";
    }

    public Map<String, Object> taskDto(BidTask t, Map<String, BidTask> byCode, Map<Long, String> names) {
        return Maps.of("id", t.getId(), "bidId", t.getBidId(), "code", t.getCode(), "parentCode", t.getParentCode(), "name", t.getName(),
                "stage", t.getStage(), "area", t.getArea(), "roleCode", t.getRoleCode(), "assigneeId", t.getAssigneeId(),
                "assigneeName", names.get(t.getAssigneeId()), "dueDate", t.getDueDate(), "status", t.getStatus(),
                "state", state(t, byCode), "required", t.isRequired(), "dependsOn", t.getDependsOn(), "note", t.getNote(),
                "doneAt", t.getDoneAt(), "doneBy", names.get(t.getDoneBy()));
    }

    /** Ke hoach cua goi: danh sach viec + tong hop tien do, bi chan, du bao */
    public Map<String, Object> planOf(Bid b) {
        List<BidTask> list = tasks.findByBidIdOrderBySortAsc(b.getId());
        Map<String, BidTask> byCode = new HashMap<>();
        list.forEach(t -> byCode.put(t.getCode(), t));
        Map<Long, String> names = names();
        List<Map<String, Object>> rows = list.stream().map(t -> taskDto(t, byCode, names)).toList();
        long countable = list.stream().filter(t -> t.getStage() <= 4 && !"SKIPPED".equals(t.getStatus())).count();
        long done = list.stream().filter(t -> t.getStage() <= 4 && "DONE".equals(t.getStatus())).count();
        long blocked = list.stream().filter(t -> "BLOCKED".equals(t.getStatus())).count();
        long late = rows.stream().filter(r -> String.valueOf(r.get("state")).startsWith("LATE")).count();
        // du bao: so ngay con lai den han nop tru so ngay tre lon nhat cua viec dang mo
        Long slack = null;
        if (b.getSubmitDeadline() != null && "DANG".equals(b.getStatus())) {
            long maxLate = list.stream().filter(BidTask::isOpen).filter(t -> t.getDueDate() != null && t.getDueDate().isBefore(LocalDate.now()))
                    .mapToLong(t -> ChronoUnit.DAYS.between(t.getDueDate(), LocalDate.now())).max().orElse(0);
            slack = ChronoUnit.DAYS.between(LocalDate.now(), b.getSubmitDeadline()) - maxLate;
        }
        Map<String, Long> byPerson = new TreeMap<>();
        list.stream().filter(BidTask::isOpen).forEach(t -> byPerson.merge(Optional.ofNullable(names.get(t.getAssigneeId())).orElse("(chưa giao)"), 1L, Long::sum));
        return Maps.of("tasks", rows, "summary", Maps.of("total", countable, "done", done,
                "percent", countable == 0 ? 0 : Math.round(done * 100.0 / countable), "blocked", blocked, "late", late,
                "slackDays", slack, "confirmed", b.isPlanConfirmed(), "openByPerson", byPerson));
    }
}
