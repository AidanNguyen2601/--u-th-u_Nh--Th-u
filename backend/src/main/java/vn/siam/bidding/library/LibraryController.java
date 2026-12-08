package vn.siam.bidding.library;

import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import vn.siam.bidding.audit.AuditService;
import vn.siam.bidding.catalog.RefData;
import vn.siam.bidding.common.ApiException;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.security.AccessService;
import vn.siam.bidding.security.AccessService.Level;
import vn.siam.bidding.security.AuthUser;
import vn.siam.bidding.security.CurrentUser;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;

/** P08 Thu vien: ho so nang luc, chung chi (canh bao het han). */
@RestController
@RequestMapping("/api/library")
public class LibraryController {
    public static final int WARN_DAYS = 30;
    private final CapabilityDocRepo repo;
    private final AccessService access;
    private final AuditService audit;
    private final RefData ref;

    public LibraryController(CapabilityDocRepo repo, AccessService access, AuditService audit, RefData ref) {
        this.repo = repo;
        this.access = access;
        this.audit = audit;
        this.ref = ref;
    }

    public static Map<String, Object> expiry(LocalDate d) {
        if (d == null) return Maps.of("key", "none", "label", "Không thời hạn", "tone", "");
        long n = ChronoUnit.DAYS.between(LocalDate.now(), d);
        if (n < 0) return Maps.of("key", "expired", "label", "Đã hết hạn " + (-n) + " ngày", "tone", "danger", "days", n);
        if (n <= WARN_DAYS) return Maps.of("key", "soon", "label", "Sắp hết hạn, còn " + n + " ngày", "tone", "warning", "days", n);
        return Maps.of("key", "ok", "label", "Còn hạn", "tone", "success", "days", n);
    }

    @GetMapping
    public Map<String, Object> list(@RequestParam(required = false) String category, @RequestParam(required = false) String q) {
        AuthUser u = CurrentUser.get();
        access.require(u, "p-library", Level.VIEW);
        Map<String, String> cats = ref.names("CAP_CATEGORY");
        String qq = q == null ? "" : q.toLowerCase();
        List<Map<String, Object>> items = repo.findAllByOrderByCategoryAscCodeAsc().stream()
                .filter(d -> category == null || category.isBlank() || category.equals(d.getCategory()))
                .filter(d -> qq.isEmpty() || d.getName().toLowerCase().contains(qq) || d.getCode().toLowerCase().contains(qq))
                .map(d -> Maps.of("id", d.getId(), "code", d.getCode(), "name", d.getName(), "category", d.getCategory(),
                        "categoryName", cats.getOrDefault(d.getCategory(), d.getCategory()), "issuer", d.getIssuer(), "issuedAt", d.getIssuedAt(),
                        "expiryDate", d.getExpiryDate(), "expiry", expiry(d.getExpiryDate()), "note", d.getNote(),
                        "updatedBy", ref.userName(d.getUpdatedBy()), "updatedAt", d.getUpdatedAt())).toList();
        return Maps.of("canEdit", access.can(u, "p-library", Level.EDIT), "categories", cats, "items", items);
    }

    @PostMapping
    @Transactional
    public Map<String, Object> create(@RequestBody Map<String, Object> b) { return save(null, b); }

    @PutMapping("/{id}")
    @Transactional
    public Map<String, Object> update(@PathVariable Long id, @RequestBody Map<String, Object> b) { return save(id, b); }

    @DeleteMapping("/{id}")
    @Transactional
    public Map<String, Object> delete(@PathVariable Long id) {
        AuthUser u = CurrentUser.get();
        access.require(u, "p-library", Level.EDIT);
        CapabilityDoc d = repo.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy hồ sơ"));
        repo.delete(d);
        audit.log("DATA", "Xóa hồ sơ năng lực", d.getCode(), d.getName());
        return Maps.of("ok", true);
    }

    private Map<String, Object> save(Long id, Map<String, Object> b) {
        AuthUser u = CurrentUser.get();
        access.require(u, "p-library", Level.EDIT);
        CapabilityDoc d = id == null ? new CapabilityDoc() : repo.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy hồ sơ"));
        if (b.containsKey("code")) d.setCode(Maps.str(b, "code"));
        if (b.containsKey("name")) d.setName(Maps.str(b, "name"));
        if (b.containsKey("category")) d.setCategory(Maps.str(b, "category"));
        if (b.containsKey("issuer")) d.setIssuer(Maps.str(b, "issuer"));
        if (b.containsKey("issuedAt")) d.setIssuedAt(date(Maps.str(b, "issuedAt")));
        if (b.containsKey("expiryDate")) d.setExpiryDate(date(Maps.str(b, "expiryDate")));
        if (b.containsKey("note")) d.setNote(Maps.str(b, "note"));
        if (d.getCode() == null || d.getName() == null || d.getCategory() == null) throw ApiException.bad("Cần mã, tên và nhóm hồ sơ");
        if (id == null && repo.existsByCode(d.getCode())) throw ApiException.conflict("Mã hồ sơ đã tồn tại");
        d.setUpdatedBy(u.id());
        d.setUpdatedAt(OffsetDateTime.now());
        repo.save(d);
        audit.log("DATA", id == null ? "Thêm hồ sơ năng lực" : "Sửa hồ sơ năng lực", d.getCode(), d.getName());
        return Maps.of("id", d.getId());
    }

    private static LocalDate date(String s) { return s == null || s.isBlank() ? null : LocalDate.parse(s); }
}
