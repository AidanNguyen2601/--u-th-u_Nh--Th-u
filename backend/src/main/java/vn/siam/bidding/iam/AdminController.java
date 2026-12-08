package vn.siam.bidding.iam;

import org.springframework.web.bind.annotation.*;
import vn.siam.bidding.catalog.ApprovalRule;
import vn.siam.bidding.catalog.CatalogItem;
import vn.siam.bidding.catalog.PlanTemplate;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.security.AccessService;
import vn.siam.bidding.security.AccessService.Level;
import vn.siam.bidding.security.CurrentUser;

import java.util.List;
import java.util.Map;

/** Chi vai co quyen "Quan tri" (p-admin = Sua). */
@RestController
@RequestMapping("/api/admin")
public class AdminController {
    private final AdminService svc;
    private final AccessService access;

    public AdminController(AdminService svc, AccessService access) {
        this.svc = svc;
        this.access = access;
    }

    @ModelAttribute
    void guard() { access.require(CurrentUser.get(), "p-admin", Level.EDIT); }

    // ---- nguoi dung ----
    @GetMapping("/users")
    public List<Map<String, Object>> users(@RequestParam(required = false) String q, @RequestParam(required = false) String status,
                                           @RequestParam(required = false) Long roleId) { return svc.listUsers(q, status, roleId); }

    @GetMapping("/users/{id}") public Map<String, Object> user(@PathVariable Long id) { return svc.getUser(id); }

    @PostMapping("/users") public Map<String, Object> createUser(@RequestBody Map<String, Object> b) { return svc.createUser(b); }

    @PutMapping("/users/{id}") public Map<String, Object> updateUser(@PathVariable Long id, @RequestBody Map<String, Object> b) { return svc.updateUser(id, b); }

    @PostMapping("/users/{id}/reset-password") public Map<String, Object> reset(@PathVariable Long id) { return svc.resetPassword(id); }

    /** body: { dataScope: ALL|DEPT|OWN|NONE|null, filters: {REGION:[..], INVESTOR:[..], METHOD:[..]} } */
    @PutMapping("/users/{id}/data-scope")
    public Map<String, Object> userScope(@PathVariable Long id, @RequestBody Map<String, Object> b) {
        svc.setUserScope(id, b);
        return svc.getUser(id);
    }

    // ---- phong ban ----
    @GetMapping("/departments") public List<Department> depts() { return svc.listDepts(); }

    @PostMapping("/departments") public Department createDept(@RequestBody Map<String, Object> b) { return svc.saveDept(null, b); }

    @PutMapping("/departments/{id}") public Department updateDept(@PathVariable Long id, @RequestBody Map<String, Object> b) { return svc.saveDept(id, b); }

    // ---- vai tro + vung du lieu ----
    @GetMapping("/roles") public List<Map<String, Object>> roles() { return svc.listRoles(); }

    @PostMapping("/roles") public Map<String, Object> createRole(@RequestBody Map<String, Object> b) { return svc.saveRole(null, b); }

    @PutMapping("/roles/{id}") public Map<String, Object> updateRole(@PathVariable Long id, @RequestBody Map<String, Object> b) { return svc.saveRole(id, b); }

    @DeleteMapping("/roles/{id}")
    public Map<String, Object> deleteRole(@PathVariable Long id) {
        svc.deleteRole(id);
        return Maps.of("ok", true);
    }

    @PutMapping("/roles/{id}/data-scope")
    public Map<String, Object> roleScope(@PathVariable Long id, @RequestBody Map<String, Object> b) {
        svc.setRoleScope(id, b);
        return Maps.of("ok", true);
    }

    // ---- ma tran quyen chuc nang ----
    @GetMapping("/permissions") public Map<String, Object> matrix() { return svc.matrix(); }

    @PutMapping("/permissions") public Map<String, Object> updateMatrix(@RequestBody Map<String, Object> b) { return svc.updateMatrix(b); }

    @GetMapping("/resources") public List<PermResource> resources() { return svc.resources(); }

    // ---- quyen bao cao ----
    @GetMapping("/report-permissions") public Map<String, Object> reportMatrix() { return svc.reportMatrix(); }

    @PutMapping("/report-permissions") public Map<String, Object> updateReportMatrix(@RequestBody Map<String, Object> b) { return svc.updateReportMatrix(b); }

    // ---- danh muc, cau hinh, quy trinh ----
    @GetMapping("/catalog/{type}") public List<CatalogItem> catalog(@PathVariable String type) { return svc.catalog(type); }

    @PostMapping("/catalog/{type}") public CatalogItem addCatalog(@PathVariable String type, @RequestBody Map<String, Object> b) { return svc.saveCatalog(type, null, b); }

    @PutMapping("/catalog/{type}/{id}")
    public CatalogItem editCatalog(@PathVariable String type, @PathVariable Long id, @RequestBody Map<String, Object> b) { return svc.saveCatalog(type, id, b); }

    @GetMapping("/settings") public Map<String, Object> settings() { return svc.settingsAll(); }

    @PutMapping("/settings/{key}") public Map<String, Object> saveSetting(@PathVariable String key, @RequestBody Map<String, Object> v) { return svc.saveSetting(key, v); }

    @GetMapping("/approval-rules") public List<ApprovalRule> rules() { return svc.approvalRules(); }

    @PutMapping("/approval-rules") public List<ApprovalRule> saveRules(@RequestBody List<Map<String, Object>> b) { return svc.saveApprovalRules(b); }

    @GetMapping("/plan-template") public List<PlanTemplate> tpl() { return svc.planTemplate(); }

    @PutMapping("/plan-template/{code}") public PlanTemplate saveTpl(@PathVariable String code, @RequestBody Map<String, Object> b) { return svc.savePlanTemplate(code, b); }

    // ---- nhat ky ----
    @GetMapping("/audit")
    public Map<String, Object> audit(@RequestParam(required = false) String kind, @RequestParam(required = false) String q,
                                     @RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "50") int size) {
        return svc.auditLog(kind, q, page, size);
    }
}
