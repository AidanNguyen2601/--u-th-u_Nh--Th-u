package vn.siam.bidding.report;

import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import vn.siam.bidding.audit.AuditService;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.iam.ReportDef;
import vn.siam.bidding.iam.Repos.ReportDefRepo;
import vn.siam.bidding.security.AccessService;
import vn.siam.bidding.security.AuthUser;
import vn.siam.bidding.security.CurrentUser;

import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** P09 Bao cao: danh sach bao cao duoc xem, xem 1 bao cao, xuat Excel / PDF / CSV. */
@RestController
@RequestMapping("/api/reports")
public class ReportController {
    private final ReportService svc;
    private final ReportExporter exporter;
    private final AccessService access;
    private final ReportDefRepo defs;
    private final AuditService audit;

    public ReportController(ReportService svc, ReportExporter exporter, AccessService access, ReportDefRepo defs, AuditService audit) {
        this.svc = svc;
        this.exporter = exporter;
        this.access = access;
        this.defs = defs;
        this.audit = audit;
    }

    @GetMapping
    public List<Map<String, Object>> list() {
        AuthUser u = CurrentUser.get();
        List<Map<String, Object>> out = new ArrayList<>();
        for (ReportDef d : defs.findAllByOrderBySortAsc()) {
            String l = access.reportLevel(u, d.getCode());
            if (!"NONE".equals(l)) out.add(Maps.of("code", d.getCode(), "name", d.getName(), "description", d.getDescription(),
                    "level", l, "canExport", "EXPORT".equals(l), "formats", List.of("xlsx", "pdf", "csv")));
        }
        return out;
    }

    /** Cot cua bao cao luoi ma nguoi dung duoc chon */
    @GetMapping("/BID_GRID/columns")
    public List<Map<String, Object>> gridColumns() {
        AuthUser u = CurrentUser.get();
        access.requireReport(u, "BID_GRID", false);
        return svc.gridColumns(u);
    }

    @GetMapping("/{code}")
    public ReportResult run(@PathVariable String code, @RequestParam Map<String, String> params) {
        AuthUser u = CurrentUser.get();
        access.requireReport(u, code, false);
        return svc.run(u, code, params);
    }

    /** format = xlsx | pdf | csv */
    @GetMapping("/{code}/export")
    public ResponseEntity<byte[]> export(@PathVariable String code, @RequestParam(defaultValue = "xlsx") String format,
                                         @RequestParam Map<String, String> params) {
        AuthUser u = CurrentUser.get();
        try {
            access.requireReport(u, code, true);
        } catch (RuntimeException e) {
            audit.warn("REPORT", "Bị từ chối xuất", code, "Không có quyền xuất báo cáo");
            throw e;
        }
        Map<String, String> p = new HashMap<>(params);
        p.remove("format");
        p.remove("access_token");
        ReportResult r = svc.run(u, code, p);
        ReportExporter.Output out = exporter.export(r, format);
        boolean sensitive = defs.findById(code).map(ReportDef::isHasSensitive).orElse(false);
        audit.log(sensitive ? "PRICE" : "REPORT", "Xuất báo cáo", r.title(), format.toUpperCase() + (p.isEmpty() ? "" : " · lọc " + p));
        String name = "BaoCao_" + code + "_" + LocalDate.now() + "." + out.extension();
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, ContentDisposition.attachment().filename(name, StandardCharsets.UTF_8).build().toString())
                .contentType(MediaType.parseMediaType(out.contentType()))
                .body(out.bytes());
    }
}
