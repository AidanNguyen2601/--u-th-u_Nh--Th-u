package vn.siam.bidding.pr;

import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import vn.siam.bidding.audit.AuditService;
import vn.siam.bidding.bid.Bid;
import vn.siam.bidding.bid.BidRepos.BidRepo;
import vn.siam.bidding.bid.BidRepos.BidUnitCardRepo;
import vn.siam.bidding.bid.BidService;
import vn.siam.bidding.catalog.RefData;
import vn.siam.bidding.common.ApiException;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.pr.PrRepos.PrLineRepo;
import vn.siam.bidding.pr.PrRepos.PrRepo;
import vn.siam.bidding.security.AccessService;
import vn.siam.bidding.security.AccessService.Ctx;
import vn.siam.bidding.security.AccessService.Level;
import vn.siam.bidding.security.AuthUser;
import vn.siam.bidding.security.CurrentUser;
import vn.siam.bidding.task.PlanService;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.format.DateTimeFormatter;
import java.util.*;

/** P07 Mua hang PR: lap PR tu BOM da chot, xuat tep nhap Oracle Fusion, cap nhat trang thai. */
@RestController
@RequestMapping("/api/pr")
public class PrController {
    public static final Map<String, String> STATUS = Map.of("NHAP", "Nháp", "DA_GUI", "Đã gửi", "DA_DUYET", "Đã duyệt",
            "LOI", "Lỗi gửi", "TU_CHOI", "Bị từ chối");
    private final PrRepo prs;
    private final PrLineRepo lines;
    private final BidRepo bids;
    private final BidUnitCardRepo cards;
    private final BidService bidService;
    private final AccessService access;
    private final PlanService plan;
    private final AuditService audit;
    private final RefData ref;

    public PrController(PrRepo prs, PrLineRepo lines, BidRepo bids, BidUnitCardRepo cards, BidService bidService, AccessService access,
                        PlanService plan, AuditService audit, RefData ref) {
        this.prs = prs;
        this.lines = lines;
        this.bids = bids;
        this.cards = cards;
        this.bidService = bidService;
        this.access = access;
        this.plan = plan;
        this.audit = audit;
        this.ref = ref;
    }

    private boolean seePrice(Ctx ac, Bid b) {
        return b == null ? access.can(ac.user, "pr-price", Level.VIEW) : ac.area(b, "pr-price").atLeast(Level.VIEW);
    }

    private Map<String, Object> dto(PurchaseRequest p, Bid b, Ctx ac, boolean withLines) {
        boolean price = seePrice(ac, b);
        List<PrLine> ls = lines.findByPrIdOrderByLineNoAsc(p.getId());
        BigDecimal total = price ? ls.stream().map(l -> l.getUnitPrice() == null ? BigDecimal.ZERO : l.getUnitPrice().multiply(l.getQuantity()))
                .reduce(BigDecimal.ZERO, BigDecimal::add) : null;
        Map<String, Object> m = Maps.of("id", p.getId(), "code", p.getCode(), "name", p.getName(), "status", p.getStatus(),
                "statusLabel", STATUS.get(p.getStatus()), "needBy", p.getNeedBy(), "oracleRef", p.getOracleRef(), "errorMsg", p.getErrorMsg(),
                "bidId", b == null ? null : b.getId(), "bidCode", b == null ? null : b.getCode(), "bidName", b == null ? null : b.getName(),
                "lineCount", ls.size(), "total", total, "priceRestricted", !price, "createdBy", ref.userName(p.getCreatedBy()),
                "createdAt", p.getCreatedAt(), "exportedAt", p.getExportedAt());
        if (withLines) m.put("lines", ls.stream().map(l -> Maps.of("lineNo", l.getLineNo(), "itemCode", l.getItemCode(), "description", l.getDescription(),
                "uom", l.getUom(), "quantity", l.getQuantity(), "unitPrice", price ? l.getUnitPrice() : null, "costCenter", l.getCostCenter())).toList());
        return m;
    }

    @GetMapping
    public Map<String, Object> list(@RequestParam(required = false) String status) {
        AuthUser u = CurrentUser.get();
        access.require(u, "p-pr", Level.VIEW);
        Ctx ac = access.ctx(u);
        Map<Long, Bid> bm = new HashMap<>();
        bids.findAll().forEach(b -> bm.put(b.getId(), b));
        List<Map<String, Object>> items = prs.findAllByOrderByCreatedAtDesc().stream()
                .filter(p -> status == null || status.isBlank() || status.equals(p.getStatus()))
                .filter(p -> p.getBidId() == null || ac.area(bm.get(p.getBidId()), "pr").atLeast(Level.VIEW))
                .map(p -> dto(p, p.getBidId() == null ? null : bm.get(p.getBidId()), ac, false)).toList();
        Map<String, Long> counts = new TreeMap<>();
        items.forEach(i -> counts.merge(String.valueOf(i.get("status")), 1L, Long::sum));
        return Maps.of("canEdit", access.can(u, "p-pr", Level.EDIT), "counts", counts, "statuses", STATUS, "items", items);
    }

    @GetMapping("/{id}")
    public Map<String, Object> get(@PathVariable Long id) {
        AuthUser u = CurrentUser.get();
        access.require(u, "p-pr", Level.VIEW);
        Ctx ac = access.ctx(u);
        PurchaseRequest p = prs.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy PR"));
        Bid b = p.getBidId() == null ? null : bids.findById(p.getBidId()).orElse(null);
        if (b != null) ac.requireArea(b, "pr", Level.VIEW);
        return dto(p, b, ac, true);
    }

    /** body: bidId, name, needBy, fromBom (lay dong tu BOM the R&D), lines:[{itemCode, description, uom, quantity, unitPrice, costCenter}] */
    @PostMapping
    @Transactional
    public Map<String, Object> create(@RequestBody Map<String, Object> body) {
        AuthUser u = CurrentUser.get();
        access.require(u, "p-pr", Level.EDIT);
        Ctx ac = access.ctx(u);
        Long bidId = Maps.lng(body, "bidId");
        if (bidId == null) throw ApiException.bad("Cần chọn gói thầu");
        Bid b = bids.findById(bidId).orElseThrow(() -> ApiException.notFound("Không tìm thấy gói"));
        ac.requireArea(b, "pr", Level.EDIT);
        PurchaseRequest p = new PurchaseRequest();
        p.setBidId(b.getId());
        p.setCode(String.format("PR-%s-%02d", b.getCode().substring(b.getCode().length() - 3), prs.countByBidId(b.getId()) + 1));
        p.setName(Optional.ofNullable(Maps.str(body, "name")).filter(s -> !s.isBlank()).orElse("Vật tư cho " + b.getCode()));
        p.setNeedBy(Maps.str(body, "needBy") == null || Maps.str(body, "needBy").isBlank() ? null : LocalDate.parse(Maps.str(body, "needBy")));
        p.setCreatedBy(u.id());
        prs.save(p);
        @SuppressWarnings("unchecked") List<Map<String, Object>> ls = (List<Map<String, Object>>) body.get("lines");
        if ((ls == null || ls.isEmpty()) && Maps.bool(body, "fromBom")) ls = bomLines(b);
        if (ls == null || ls.isEmpty()) throw ApiException.bad("PR cần ít nhất một dòng vật tư (hoặc chọn lấy từ BOM đã chốt)");
        saveLines(p, ls, seePrice(ac, b));
        plan.complete(b.getId(), u.id(), "P.1");
        bidService.act(b.getId(), u.id(), "Lập PR " + p.getCode(), p.getName());
        audit.log("DATA", "Lập PR", p.getCode(), b.getCode());
        return dto(p, b, ac, true);
    }

    @SuppressWarnings("unchecked")
    private List<Map<String, Object>> bomLines(Bid b) {
        var c = cards.findByBidIdAndUnit(b.getId(), "rd").orElseThrow(() -> ApiException.bad("Gói chưa có BOM"));
        if (!"CHOT".equals(c.getStatus())) throw ApiException.bad("BOM chưa được chốt");
        Object bom = c.getResult() == null ? null : c.getResult().get("bom");
        if (!(bom instanceof List<?> l) || l.isEmpty()) throw ApiException.bad("BOM không có dòng vật tư");
        List<Map<String, Object>> out = new ArrayList<>();
        for (Object o : l) {
            Map<String, Object> r = (Map<String, Object>) o;
            out.add(Maps.of("itemCode", r.get("code"), "description", r.get("name"), "uom", r.get("uom"), "quantity", r.get("qty"), "costCenter", "CC-DT"));
        }
        return out;
    }

    private void saveLines(PurchaseRequest p, List<Map<String, Object>> ls, boolean price) {
        lines.deleteByPr(p.getId());
        int n = 1;
        for (Map<String, Object> m : ls) {
            PrLine l = new PrLine();
            l.setPrId(p.getId());
            l.setLineNo(n++);
            l.setItemCode(Maps.str(m, "itemCode"));
            l.setDescription(Optional.ofNullable(Maps.str(m, "description")).orElseThrow(() -> ApiException.bad("Dòng " + l.getLineNo() + " thiếu mô tả")));
            l.setUom(Maps.str(m, "uom"));
            l.setQuantity(Optional.ofNullable(Maps.dec(m.get("quantity"))).orElse(BigDecimal.ZERO));
            if (price) l.setUnitPrice(Maps.dec(m.get("unitPrice")));
            l.setCostCenter(Maps.str(m, "costCenter"));
            lines.save(l);
        }
    }

    @PutMapping("/{id}")
    @Transactional
    public Map<String, Object> update(@PathVariable Long id, @RequestBody Map<String, Object> body) {
        AuthUser u = CurrentUser.get();
        access.require(u, "p-pr", Level.EDIT);
        Ctx ac = access.ctx(u);
        PurchaseRequest p = prs.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy PR"));
        Bid b = p.getBidId() == null ? null : bids.findById(p.getBidId()).orElse(null);
        if (b != null) ac.requireArea(b, "pr", Level.EDIT);
        if (!Set.of("NHAP", "LOI", "TU_CHOI").contains(p.getStatus())) throw ApiException.bad("Chỉ sửa PR nháp, lỗi gửi hoặc bị từ chối");
        if (body.containsKey("name")) p.setName(Maps.str(body, "name"));
        if (body.containsKey("needBy")) p.setNeedBy(Maps.str(body, "needBy") == null ? null : LocalDate.parse(Maps.str(body, "needBy")));
        @SuppressWarnings("unchecked") List<Map<String, Object>> ls = (List<Map<String, Object>>) body.get("lines");
        if (ls != null) saveLines(p, ls, seePrice(ac, b));
        if (!"NHAP".equals(p.getStatus())) { p.setStatus("NHAP"); p.setErrorMsg(null); }
        p.setUpdatedAt(OffsetDateTime.now());
        return dto(p, b, ac, true);
    }

    /** Cap nhat trang thai tu Oracle (tay hoac tich hop sau): DA_DUYET | LOI | TU_CHOI */
    @PostMapping("/{id}/status")
    @Transactional
    public Map<String, Object> status(@PathVariable Long id, @RequestBody Map<String, Object> body) {
        AuthUser u = CurrentUser.get();
        access.require(u, "p-pr", Level.EDIT);
        Ctx ac = access.ctx(u);
        PurchaseRequest p = prs.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy PR"));
        String st = Maps.str(body, "status");
        if (!Set.of("DA_DUYET", "LOI", "TU_CHOI").contains(st)) throw ApiException.bad("Trạng thái không hợp lệ");
        if (!"DA_GUI".equals(p.getStatus())) throw ApiException.bad("Chỉ cập nhật PR đã gửi Oracle");
        p.setStatus(st);
        p.setOracleRef(Maps.str(body, "oracleRef"));
        p.setErrorMsg(Maps.str(body, "errorMsg"));
        p.setUpdatedAt(OffsetDateTime.now());
        Bid b = p.getBidId() == null ? null : bids.findById(p.getBidId()).orElse(null);
        audit.log("SYS", "Đồng bộ Oracle", p.getCode(), STATUS.get(st) + (p.getErrorMsg() == null ? "" : ": " + p.getErrorMsg()), "LOI".equals(st) || "TU_CHOI".equals(st) ? "WARN" : "INFO", null, null);
        return dto(p, b, ac, true);
    }

    /**
     * Xuat tep nhap Oracle Fusion (CSV, UTF-8 BOM). Ten cot theo mau gia dinh (cho khach xac nhan, K8).
     * body: { ids: [..] }
     */
    @PostMapping("/export")
    @Transactional
    public ResponseEntity<byte[]> export(@RequestBody Map<String, Object> body) {
        AuthUser u = CurrentUser.get();
        access.require(u, "p-pr", Level.EDIT);
        Ctx ac = access.ctx(u);
        @SuppressWarnings("unchecked") List<Object> ids = (List<Object>) body.getOrDefault("ids", List.of());
        if (ids.isEmpty()) throw ApiException.bad("Chọn ít nhất một PR");
        StringBuilder sb = new StringBuilder("﻿");
        sb.append("REQUISITION_NUMBER,LINE_NUMBER,ITEM_NUMBER,ITEM_DESCRIPTION,UOM_CODE,QUANTITY,UNIT_PRICE,NEED_BY_DATE,COST_CENTER,PROJECT_REFERENCE\n");
        DateTimeFormatter f = DateTimeFormatter.ofPattern("yyyy/MM/dd");
        for (Object o : ids) {
            PurchaseRequest p = prs.findById(Long.valueOf(o.toString())).orElseThrow(() -> ApiException.notFound("Không tìm thấy PR " + o));
            Bid b = p.getBidId() == null ? null : bids.findById(p.getBidId()).orElse(null);
            if (b != null) ac.requireArea(b, "pr", Level.EDIT);
            if (!Set.of("NHAP", "LOI", "TU_CHOI").contains(p.getStatus())) throw ApiException.bad(p.getCode() + " đã gửi, không xuất lại");
            for (PrLine l : lines.findByPrIdOrderByLineNoAsc(p.getId())) {
                sb.append(csv(p.getCode())).append(',').append(l.getLineNo()).append(',').append(csv(l.getItemCode())).append(',')
                        .append(csv(l.getDescription())).append(',').append(csv(l.getUom())).append(',').append(l.getQuantity().toPlainString()).append(',')
                        .append(l.getUnitPrice() == null ? "" : l.getUnitPrice().toPlainString()).append(',')
                        .append(p.getNeedBy() == null ? "" : p.getNeedBy().format(f)).append(',').append(csv(l.getCostCenter())).append(',')
                        .append(csv(b == null ? "" : b.getCode())).append('\n');
            }
            p.setStatus("DA_GUI");
            p.setErrorMsg(null);
            p.setExportedAt(OffsetDateTime.now());
            if (b != null) plan.complete(b.getId(), u.id(), "P.2");
        }
        audit.log("SYS", "Xuất tệp PR", ids.size() + " PR", "Mẫu nhập Oracle Fusion");
        String name = "PR-Oracle-" + LocalDate.now() + ".csv";
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, ContentDisposition.attachment().filename(name).build().toString())
                .contentType(new MediaType("text", "csv", StandardCharsets.UTF_8))
                .body(sb.toString().getBytes(StandardCharsets.UTF_8));
    }

    /** Ban GET de tai bang lien ket (app di dong): ?ids=1,2,3 */
    @GetMapping("/export")
    @Transactional
    public ResponseEntity<byte[]> exportGet(@RequestParam String ids) {
        return export(Map.of("ids", Arrays.stream(ids.split(",")).map(String::trim).filter(s -> !s.isEmpty()).map(s -> (Object) s).toList()));
    }

    static String csv(String s) {
        if (s == null) return "";
        return s.contains(",") || s.contains("\"") || s.contains("\n") ? "\"" + s.replace("\"", "\"\"") + "\"" : s;
    }
}
