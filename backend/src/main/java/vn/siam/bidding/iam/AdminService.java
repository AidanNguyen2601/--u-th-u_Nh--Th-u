package vn.siam.bidding.iam;

import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.siam.bidding.audit.AuditLogRepo;
import vn.siam.bidding.audit.AuditService;
import vn.siam.bidding.auth.AuthService;
import vn.siam.bidding.catalog.*;
import vn.siam.bidding.catalog.CatalogRepos.*;
import vn.siam.bidding.common.ApiException;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.iam.Repos.*;
import vn.siam.bidding.security.AccessService;

import java.math.BigDecimal;
import java.security.SecureRandom;
import java.time.OffsetDateTime;
import java.util.*;

/** Quan tri: nguoi dung, phong ban, vai tro, ma tran quyen, vung du lieu, quyen bao cao, danh muc, cau hinh, nhat ky. */
@Service
public class AdminService {
    private static final Set<String> SCOPES = Set.of("ALL", "DEPT", "OWN", "NONE");
    private static final Set<String> LEVELS = Set.of("NONE", "VIEW", "EDIT");
    private static final Set<String> RLEVELS = Set.of("NONE", "VIEW", "EXPORT");
    private static final List<String> DIMS = List.of("REGION", "INVESTOR", "METHOD");

    private final UserRepo users;
    private final RoleRepo roles;
    private final DepartmentRepo depts;
    private final PermResourceRepo resources;
    private final RolePermissionRepo rolePerms;
    private final DataScopeFilterRepo filters;
    private final ReportDefRepo reportDefs;
    private final RoleReportRepo roleReports;
    private final CatalogItemRepo items;
    private final AppSettingRepo settings;
    private final ApprovalRuleRepo rules;
    private final PlanTemplateRepo planTpl;
    private final AuditLogRepo auditRepo;
    private final AuditService audit;
    private final AccessService access;
    private final PasswordEncoder encoder;

    public AdminService(UserRepo users, RoleRepo roles, DepartmentRepo depts, PermResourceRepo resources, RolePermissionRepo rolePerms,
                        DataScopeFilterRepo filters, ReportDefRepo reportDefs, RoleReportRepo roleReports, CatalogItemRepo items,
                        AppSettingRepo settings, ApprovalRuleRepo rules, PlanTemplateRepo planTpl, AuditLogRepo auditRepo,
                        AuditService audit, AccessService access, PasswordEncoder encoder) {
        this.users = users;
        this.roles = roles;
        this.depts = depts;
        this.resources = resources;
        this.rolePerms = rolePerms;
        this.filters = filters;
        this.reportDefs = reportDefs;
        this.roleReports = roleReports;
        this.items = items;
        this.settings = settings;
        this.rules = rules;
        this.planTpl = planTpl;
        this.auditRepo = auditRepo;
        this.audit = audit;
        this.access = access;
        this.encoder = encoder;
    }

    // ======================= Nguoi dung =======================
    public List<Map<String, Object>> listUsers(String q, String status, Long roleId) {
        Map<Long, Role> rm = roleMap();
        Map<Long, Department> dm = deptMap();
        String qq = q == null ? "" : q.trim().toLowerCase();
        return users.findAllByOrderByFullNameAsc().stream()
                .filter(u -> qq.isEmpty() || u.getFullName().toLowerCase().contains(qq) || u.getUsername().toLowerCase().contains(qq)
                        || (u.getEmail() != null && u.getEmail().toLowerCase().contains(qq)))
                .filter(u -> status == null || status.isBlank() || status.equals(u.getStatus()))
                .filter(u -> roleId == null || roleId.equals(u.getRoleId()))
                .map(u -> userDto(u, rm, dm)).toList();
    }

    public Map<String, Object> getUser(Long id) {
        User u = users.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy người dùng"));
        Map<String, Object> m = userDto(u, roleMap(), deptMap());
        m.put("scopeFilters", filterDto("USER", id));
        return m;
    }

    private Map<String, Object> userDto(User u, Map<Long, Role> rm, Map<Long, Department> dm) {
        Role r = rm.get(u.getRoleId());
        Department d = u.getDepartmentId() == null ? null : dm.get(u.getDepartmentId());
        return Maps.of("id", u.getId(), "username", u.getUsername(), "fullName", u.getFullName(), "email", u.getEmail(),
                "phone", u.getPhone(), "departmentId", u.getDepartmentId(), "department", d == null ? null : d.getName(),
                "roleId", u.getRoleId(), "roleCode", r == null ? null : r.getCode(), "roleName", r == null ? null : r.getName(),
                "status", u.getStatus(), "mfaEnabled", u.isMfaEnabled(), "lastLoginAt", u.getLastLoginAt(),
                "dataScope", u.getDataScope(), "effectiveScope", u.getDataScope() != null ? u.getDataScope() : r == null ? null : r.getDataScope(),
                "lockedUntil", u.getLockedUntil());
    }

    /** Tao tai khoan; tra ve mat khau tam neu khong nhap */
    @Transactional
    public Map<String, Object> createUser(Map<String, Object> b) {
        String username = req(b, "username").toLowerCase();
        if (!username.matches("[a-z0-9._-]{3,60}")) throw ApiException.bad("Tên đăng nhập chỉ gồm chữ thường, số, dấu . _ - (3–60 ký tự)");
        if (users.findByUsernameIgnoreCase(username).isPresent()) throw ApiException.conflict("Tên đăng nhập đã tồn tại");
        User u = new User();
        u.setUsername(username);
        applyUser(u, b);
        String pw = Maps.str(b, "password");
        boolean temp = pw == null || pw.isBlank();
        if (temp) pw = tempPassword(); else AuthService.validatePassword(pw);
        u.setPasswordHash(encoder.encode(pw));
        u.setMustChangePw(temp || Maps.bool(b, "mustChangePassword"));
        users.save(u);
        if (b.get("scopeFilters") instanceof Map<?, ?> f) {
            @SuppressWarnings("unchecked") Map<String, Object> fm = (Map<String, Object>) f;
            saveFilters("USER", u.getId(), fm);
        }
        audit.log("PERM", "Tạo người dùng", username, "Vai " + roleCode(u.getRoleId()));
        Map<String, Object> m = getUser(u.getId());
        if (temp) m.put("temporaryPassword", pw);
        return m;
    }

    @Transactional
    public Map<String, Object> updateUser(Long id, Map<String, Object> b) {
        User u = users.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy người dùng"));
        String beforeRole = roleCode(u.getRoleId());
        String beforeScope = u.getDataScope();
        String beforeStatus = u.getStatus();
        applyUser(u, b);
        String afterRole = roleCode(u.getRoleId());
        if (!Objects.equals(beforeRole, afterRole)) audit.log("PERM", "Đổi vai", u.getUsername(), null, "INFO", beforeRole, afterRole);
        if (!Objects.equals(beforeScope, u.getDataScope()))
            audit.log("PERM", "Đổi vùng dữ liệu", u.getUsername(), null, "INFO", beforeScope, u.getDataScope());
        if (!Objects.equals(beforeStatus, u.getStatus()))
            audit.log("SYS", "Người dùng", u.getUsername(), "Đổi trạng thái", "INFO", beforeStatus, u.getStatus());
        if (b.get("scopeFilters") instanceof Map<?, ?> f) {
            @SuppressWarnings("unchecked") Map<String, Object> fm = (Map<String, Object>) f;
            saveFilters("USER", id, fm);
        }
        return getUser(id);
    }

    private void applyUser(User u, Map<String, Object> b) {
        if (b.containsKey("fullName")) u.setFullName(req(b, "fullName"));
        if (u.getFullName() == null) throw ApiException.bad("Thiếu họ tên");
        if (b.containsKey("email")) u.setEmail(Maps.str(b, "email"));
        if (b.containsKey("phone")) u.setPhone(Maps.str(b, "phone"));
        if (b.containsKey("departmentId")) u.setDepartmentId(Maps.lng(b, "departmentId"));
        if (b.containsKey("roleId")) {
            Long rid = Maps.lng(b, "roleId");
            if (rid == null || roles.findById(rid).isEmpty()) throw ApiException.bad("Vai không hợp lệ");
            u.setRoleId(rid);
        }
        if (u.getRoleId() == null) throw ApiException.bad("Thiếu vai trò");
        if (b.containsKey("dataScope")) {
            String s = Maps.str(b, "dataScope");
            if (s != null && s.isBlank()) s = null;
            if (s != null && !SCOPES.contains(s)) throw ApiException.bad("Phạm vi dữ liệu không hợp lệ");
            u.setDataScope(s);
        }
        if (b.containsKey("status")) {
            String s = Maps.str(b, "status");
            if (!Set.of("ACTIVE", "LOCKED", "INACTIVE").contains(s)) throw ApiException.bad("Trạng thái không hợp lệ");
            if ("ACTIVE".equals(s)) { u.setFailedCount(0); u.setLockedUntil(null); }
            if ("LOCKED".equals(s)) u.setLockedUntil(null);   // khoa boi quan tri: khong tu mo
            u.setStatus(s);
        }
        if (b.containsKey("mfaEnabled") && !Maps.bool(b, "mfaEnabled")) u.setMfaEnabled(false);
        u.setUpdatedAt(OffsetDateTime.now());
    }

    @Transactional
    public Map<String, Object> resetPassword(Long id) {
        User u = users.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy người dùng"));
        String pw = tempPassword();
        u.setPasswordHash(encoder.encode(pw));
        u.setMustChangePw(true);
        u.setFailedCount(0);
        u.setLockedUntil(null);
        if ("LOCKED".equals(u.getStatus())) u.setStatus("ACTIVE");
        audit.log("PERM", "Đặt lại mật khẩu", u.getUsername(), null);
        return Maps.of("temporaryPassword", pw);
    }

    @Transactional
    public void setUserScope(Long id, Map<String, Object> b) {
        User u = users.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy người dùng"));
        String before = u.getDataScope() + " " + filterDto("USER", id);
        if (b.containsKey("dataScope")) {
            Map<String, Object> m = new HashMap<>();
            m.put("dataScope", b.get("dataScope"));
            applyUser(u, m);
        }
        @SuppressWarnings("unchecked") Map<String, Object> f = (Map<String, Object>) b.getOrDefault("filters", Map.of());
        saveFilters("USER", id, f);
        audit.log("PERM", "Đổi vùng dữ liệu", u.getUsername(), null, "INFO", before, u.getDataScope() + " " + filterDto("USER", id));
    }

    private static String tempPassword() {
        String chars = "abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ";
        SecureRandom r = new SecureRandom();
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < 6; i++) sb.append(chars.charAt(r.nextInt(chars.length())));
        return sb.append(100 + r.nextInt(900)).toString();
    }

    // ======================= Phong ban =======================
    public List<Department> listDepts() { return depts.findAll(Sort.by("id")); }

    @Transactional
    public Department saveDept(Long id, Map<String, Object> b) {
        Department d = id == null ? new Department() : depts.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy phòng ban"));
        if (b.containsKey("code")) d.setCode(req(b, "code"));
        if (b.containsKey("name")) d.setName(req(b, "name"));
        if (b.containsKey("headName")) d.setHeadName(Maps.str(b, "headName"));
        if (b.containsKey("note")) d.setNote(Maps.str(b, "note"));
        if (b.containsKey("active")) d.setActive(Maps.bool(b, "active"));
        if (d.getCode() == null || d.getName() == null) throw ApiException.bad("Cần mã và tên phòng ban");
        audit.log("DATA", id == null ? "Tạo phòng ban" : "Sửa phòng ban", d.getName(), null);
        return depts.save(d);
    }

    // ======================= Vai tro =======================
    public List<Map<String, Object>> listRoles() {
        Map<Long, Long> counts = new HashMap<>();
        users.findAll().forEach(u -> counts.merge(u.getRoleId(), 1L, Long::sum));
        return roles.findAllByOrderBySortAsc().stream().map(r -> Maps.of("id", r.getId(), "code", r.getCode(), "name", r.getName(),
                "description", r.getDescription(), "system", r.isSystem(), "dataScope", r.getDataScope(), "homeRoute", r.getHomeRoute(),
                "userCount", counts.getOrDefault(r.getId(), 0L), "scopeFilters", filterDto("ROLE", r.getId()))).toList();
    }

    @Transactional
    public Map<String, Object> saveRole(Long id, Map<String, Object> b) {
        Role r;
        if (id == null) {
            r = new Role();
            String code = req(b, "code").toLowerCase();
            if (!code.matches("[a-z0-9_-]{2,30}")) throw ApiException.bad("Mã vai chỉ gồm chữ thường, số, _ -");
            if (roles.findByCode(code).isPresent()) throw ApiException.conflict("Mã vai đã tồn tại");
            r.setCode(code);
            r.setSort(roles.findAll().stream().mapToInt(Role::getSort).max().orElse(0) + 1);
        } else {
            r = roles.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy vai"));
        }
        if (b.containsKey("name")) r.setName(req(b, "name"));
        if (b.containsKey("description")) r.setDescription(Maps.str(b, "description"));
        if (b.containsKey("homeRoute")) r.setHomeRoute(Maps.str(b, "homeRoute"));
        if (b.containsKey("dataScope")) {
            String s = Maps.str(b, "dataScope");
            if (!SCOPES.contains(s)) throw ApiException.bad("Phạm vi dữ liệu không hợp lệ");
            if (r.getId() != null && !s.equals(r.getDataScope()))
                audit.log("PERM", "Đổi vùng dữ liệu của vai", r.getCode(), null, "INFO", r.getDataScope(), s);
            r.setDataScope(s);
        }
        if (r.getName() == null) throw ApiException.bad("Thiếu tên vai");
        roles.save(r);
        if (id == null) {
            Long copyFrom = Maps.lng(b, "copyFromRoleId");
            Map<String, RolePermission> src = new HashMap<>();
            if (copyFrom != null) rolePerms.findByRoleId(copyFrom).forEach(p -> src.put(p.getResourceCode(), p));
            for (PermResource res : resources.findAll()) {
                RolePermission p = new RolePermission();
                p.setRoleId(r.getId());
                p.setResourceCode(res.getCode());
                RolePermission s = src.get(res.getCode());
                p.setLevel(s != null ? s.getLevel() : "p-tasks".equals(res.getCode()) ? "VIEW" : "NONE");
                p.setOwnOnly(s != null && s.isOwnOnly());
                if (res.lockedFor(r.getCode())) p.setLevel("NONE");
                rolePerms.save(p);
            }
            if (copyFrom != null) {
                for (RoleReport s : roleReports.findByRoleId(copyFrom)) {
                    RoleReport rr = new RoleReport();
                    rr.setRoleId(r.getId());
                    rr.setReportCode(s.getReportCode());
                    rr.setLevel(s.getLevel());
                    roleReports.save(rr);
                }
            }
            audit.log("PERM", "Tạo vai", r.getCode(), copyFrom == null ? "Vai mới, chưa có quyền" : "Sao chép quyền từ vai #" + copyFrom);
        }
        if (b.get("scopeFilters") instanceof Map<?, ?> f) {
            @SuppressWarnings("unchecked") Map<String, Object> fm = (Map<String, Object>) f;
            saveFilters("ROLE", r.getId(), fm);
        }
        access.invalidate();
        Long rid = r.getId();
        return listRoles().stream().filter(m -> m.get("id").equals(rid)).findFirst().orElseThrow();
    }

    @Transactional
    public void deleteRole(Long id) {
        Role r = roles.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy vai"));
        if (r.isSystem()) throw ApiException.bad("Không xóa được vai hệ thống");
        if (users.findAll().stream().anyMatch(u -> id.equals(u.getRoleId())))
            throw ApiException.bad("Vai đang có người dùng, chuyển người dùng sang vai khác trước");
        filters.deleteSubject("ROLE", id);
        roles.delete(r);
        access.invalidate();
        audit.log("PERM", "Xóa vai", r.getCode(), null);
    }

    // ======================= Ma tran quyen chuc nang =======================
    public Map<String, Object> matrix() {
        List<Role> rs = roles.findAllByOrderBySortAsc();
        Map<String, Map<Long, RolePermission>> byRes = new HashMap<>();
        rolePerms.findAll().forEach(p -> byRes.computeIfAbsent(p.getResourceCode(), k -> new HashMap<>()).put(p.getRoleId(), p));
        List<Map<String, Object>> rows = new ArrayList<>();
        for (PermResource res : resources.findAllByOrderBySortAsc()) {
            Map<String, Object> cells = new LinkedHashMap<>();
            for (Role r : rs) {
                RolePermission p = byRes.getOrDefault(res.getCode(), Map.of()).get(r.getId());
                cells.put(r.getCode(), Maps.of("level", p == null ? "NONE" : p.getLevel(), "ownOnly", p != null && p.isOwnOnly(),
                        "locked", res.lockedFor(r.getCode()) || ("p-admin".equals(res.getCode()) && "it".equals(r.getCode()))));
            }
            rows.add(Maps.of("code", res.getCode(), "group", res.getGrp(), "label", res.getLabel(), "hint", res.getHint(),
                    "sensitive", res.isSensitive(), "cells", cells));
        }
        return Maps.of("roles", rs.stream().map(r -> Maps.of("id", r.getId(), "code", r.getCode(), "name", r.getName())).toList(), "rows", rows);
    }

    /** body: { changes: [ {resource, role, level, ownOnly} ] } */
    @Transactional
    public Map<String, Object> updateMatrix(Map<String, Object> b) {
        @SuppressWarnings("unchecked") List<Map<String, Object>> changes = (List<Map<String, Object>>) b.getOrDefault("changes", List.of());
        int n = 0;
        for (Map<String, Object> c : changes) {
            String resCode = req(c, "resource");
            Role r = roles.findByCode(req(c, "role")).orElseThrow(() -> ApiException.bad("Vai không tồn tại"));
            PermResource res = resources.findById(resCode).orElseThrow(() -> ApiException.bad("Mục quyền không tồn tại: " + resCode));
            String level = req(c, "level");
            if (!LEVELS.contains(level)) throw ApiException.bad("Mức quyền không hợp lệ");
            if (res.lockedFor(r.getCode()) && !"NONE".equals(level))
                throw ApiException.bad("Ô bị khóa: vai " + r.getName() + " không được cấp quyền " + res.getLabel() + " (bảo mật)");
            if ("p-admin".equals(resCode) && "it".equals(r.getCode()) && !"EDIT".equals(level))
                throw ApiException.bad("Không tự tước quyền quản trị của vai Quản trị IT");
            RolePermission p = rolePerms.findById(new RolePermission.Key(r.getId(), resCode)).orElseGet(() -> {
                RolePermission x = new RolePermission();
                x.setRoleId(r.getId());
                x.setResourceCode(resCode);
                return x;
            });
            String before = p.getLevel() + (p.isOwnOnly() ? " (chỉ gói mình)" : "");
            p.setLevel(level);
            if (c.containsKey("ownOnly")) p.setOwnOnly(Maps.bool(c, "ownOnly"));
            rolePerms.save(p);
            String after = p.getLevel() + (p.isOwnOnly() ? " (chỉ gói mình)" : "");
            if (!before.equals(after)) {
                audit.log("PERM", "Phân quyền", "Vai " + r.getName(), res.getLabel(), "INFO", before, after);
                n++;
            }
        }
        access.invalidate();
        return Maps.of("changed", n);
    }

    // ======================= Vung du lieu =======================
    private Map<String, List<String>> filterDto(String type, Long id) {
        Map<String, List<String>> m = new LinkedHashMap<>();
        DIMS.forEach(d -> m.put(d, new ArrayList<>()));
        filters.findBySubjectTypeAndSubjectId(type, id).forEach(f -> m.get(f.getDimension()).add(f.getValueCode()));
        return m;
    }

    private void saveFilters(String type, Long id, Map<String, Object> b) {
        filters.deleteSubject(type, id);
        filters.flush();
        for (String dim : DIMS) {
            if (b.get(dim) instanceof Collection<?> list) {
                for (Object code : new LinkedHashSet<>(list)) {
                    DataScopeFilter f = new DataScopeFilter();
                    f.setSubjectType(type);
                    f.setSubjectId(id);
                    f.setDimension(dim);
                    f.setValueCode(String.valueOf(code));
                    filters.save(f);
                }
            }
        }
    }

    @Transactional
    public void setRoleScope(Long roleId, Map<String, Object> b) {
        Role r = roles.findById(roleId).orElseThrow(() -> ApiException.notFound("Không tìm thấy vai"));
        String before = r.getDataScope() + " " + filterDto("ROLE", roleId);
        if (b.containsKey("dataScope")) {
            String s = Maps.str(b, "dataScope");
            if (!SCOPES.contains(s)) throw ApiException.bad("Phạm vi dữ liệu không hợp lệ");
            r.setDataScope(s);
        }
        @SuppressWarnings("unchecked") Map<String, Object> f = (Map<String, Object>) b.getOrDefault("filters", Map.of());
        saveFilters("ROLE", roleId, f);
        audit.log("PERM", "Đổi vùng dữ liệu của vai", r.getName(), null, "INFO", before, r.getDataScope() + " " + filterDto("ROLE", roleId));
        access.invalidate();
    }

    // ======================= Quyen bao cao =======================
    public Map<String, Object> reportMatrix() {
        List<Role> rs = roles.findAllByOrderBySortAsc();
        Map<String, Map<Long, String>> m = new HashMap<>();
        roleReports.findAll().forEach(r -> m.computeIfAbsent(r.getReportCode(), k -> new HashMap<>()).put(r.getRoleId(), r.getLevel()));
        List<Map<String, Object>> rows = reportDefs.findAllByOrderBySortAsc().stream().map(d -> {
            Map<String, Object> cells = new LinkedHashMap<>();
            rs.forEach(r -> cells.put(r.getCode(), m.getOrDefault(d.getCode(), Map.of()).getOrDefault(r.getId(), "NONE")));
            return Maps.of("code", d.getCode(), "name", d.getName(), "description", d.getDescription(), "hasSensitive", d.isHasSensitive(), "cells", cells);
        }).toList();
        return Maps.of("roles", rs.stream().map(r -> Maps.of("id", r.getId(), "code", r.getCode(), "name", r.getName())).toList(), "rows", rows);
    }

    /** body: { changes: [ {report, role, level} ] } */
    @Transactional
    public Map<String, Object> updateReportMatrix(Map<String, Object> b) {
        @SuppressWarnings("unchecked") List<Map<String, Object>> changes = (List<Map<String, Object>>) b.getOrDefault("changes", List.of());
        int n = 0;
        for (Map<String, Object> c : changes) {
            String code = req(c, "report");
            ReportDef d = reportDefs.findById(code).orElseThrow(() -> ApiException.bad("Báo cáo không tồn tại"));
            Role r = roles.findByCode(req(c, "role")).orElseThrow(() -> ApiException.bad("Vai không tồn tại"));
            String level = req(c, "level");
            if (!RLEVELS.contains(level)) throw ApiException.bad("Mức quyền báo cáo không hợp lệ");
            if ("it".equals(r.getCode()) && d.isHasSensitive() && !"NONE".equals(level))
                throw ApiException.bad("Quản trị IT không xem báo cáo có số liệu giá");
            RoleReport.Key k = new RoleReport.Key();
            k.setRoleId(r.getId());
            k.setReportCode(code);
            RoleReport rr = roleReports.findById(k).orElseGet(() -> {
                RoleReport x = new RoleReport();
                x.setRoleId(r.getId());
                x.setReportCode(code);
                return x;
            });
            String before = rr.getLevel();
            rr.setLevel(level);
            roleReports.save(rr);
            if (!Objects.equals(before, level)) {
                audit.log("PERM", "Phân quyền báo cáo", "Vai " + r.getName(), d.getName(), "INFO", before, level);
                n++;
            }
        }
        access.invalidate();
        return Maps.of("changed", n);
    }

    // ======================= Danh muc, cau hinh =======================
    public List<CatalogItem> catalog(String type) { return items.findByTypeOrderBySortAsc(type.toUpperCase()); }

    @Transactional
    public CatalogItem saveCatalog(String type, Long id, Map<String, Object> b) {
        CatalogItem c = id == null ? new CatalogItem() : items.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy mục"));
        c.setType(type.toUpperCase());
        if (b.containsKey("code")) c.setCode(req(b, "code"));
        if (b.containsKey("name")) c.setName(req(b, "name"));
        if (b.get("sort") instanceof Number n) c.setSort(n.intValue());
        if (b.containsKey("hidden")) c.setHidden(Maps.bool(b, "hidden"));
        if (c.getCode() == null || c.getName() == null) throw ApiException.bad("Cần mã và tên");
        if (id == null && items.findByTypeAndCode(c.getType(), c.getCode()).isPresent()) throw ApiException.conflict("Mã đã tồn tại");
        audit.log("DATA", id == null ? "Thêm danh mục" : "Sửa danh mục", c.getType() + " · " + c.getCode(), c.getName());
        return items.save(c);
    }

    public Map<String, Object> settingsAll() {
        Map<String, Object> m = new LinkedHashMap<>();
        settings.findAll().forEach(s -> m.put(s.getKey(), s.getValue()));
        return m;
    }

    @Transactional
    public Map<String, Object> saveSetting(String key, Map<String, Object> value) {
        if (!Set.of("sla", "hq", "security", "screening").contains(key)) throw ApiException.bad("Khóa cấu hình không hợp lệ");
        AppSetting s = settings.findById(key).orElseGet(() -> {
            AppSetting x = new AppSetting();
            x.setKey(key);
            return x;
        });
        String before = String.valueOf(s.getValue());
        s.setValue(value);
        settings.save(s);
        audit.log("SYS", "Cấu hình", key, null, "INFO", before, String.valueOf(value));
        return settingsAll();
    }

    public List<ApprovalRule> approvalRules() { return rules.findAllByOrderBySortAsc(); }

    @Transactional
    public List<ApprovalRule> saveApprovalRules(List<Map<String, Object>> list) {
        int before = rules.findAll().size();
        rules.deleteAllInBatch();
        int i = 1;
        for (Map<String, Object> m : list) {
            ApprovalRule r = new ApprovalRule();
            r.setLabel(req(m, "label"));
            r.setMinValue(Optional.ofNullable(Maps.dec(m.get("minValue"))).orElse(BigDecimal.ZERO));
            r.setMaxValue(Maps.dec(m.get("maxValue")));
            String mc = Maps.str(m, "methodCode");
            r.setMethodCode(mc == null || mc.isBlank() ? null : mc);
            r.setNeedL2(!m.containsKey("needL2") || Maps.bool(m, "needL2"));
            r.setNeedL3(Maps.bool(m, "needL3"));
            r.setNeedL4(Maps.bool(m, "needL4"));
            r.setSort(i++);
            rules.save(r);
        }
        audit.log("SYS", "Chuỗi duyệt", "Ngưỡng duyệt theo giá trị", null, "INFO", before + " quy tắc", list.size() + " quy tắc");
        return approvalRules();
    }

    public List<PlanTemplate> planTemplate() { return planTpl.findAllByOrderBySortAsc(); }

    @Transactional
    public PlanTemplate savePlanTemplate(String code, Map<String, Object> b) {
        PlanTemplate t = planTpl.findById(code).orElseThrow(() -> ApiException.notFound("Không tìm thấy việc mẫu"));
        if (b.containsKey("offsetDays")) t.setOffsetDays(b.get("offsetDays") instanceof Number n ? n.intValue() : null);
        if (b.containsKey("roleCode")) t.setRoleCode(req(b, "roleCode"));
        if (b.containsKey("active")) t.setActive(Maps.bool(b, "active"));
        if (b.containsKey("name")) t.setName(req(b, "name"));
        audit.log("SYS", "Mẫu kế hoạch", code, t.getName());
        return t;
    }

    public Map<String, Object> auditLog(String kind, String q, int page, int size) {
        var p = auditRepo.search(kind == null || kind.isBlank() ? null : kind, q == null || q.isBlank() ? null : "%" + q.toLowerCase() + "%",
                PageRequest.of(Math.max(page, 0), Math.min(Math.max(size, 1), 200)));
        return Maps.of("total", p.getTotalElements(), "page", page, "items", p.getContent());
    }

    public List<PermResource> resources() { return resources.findAllByOrderBySortAsc(); }

    // ======================= tien ich =======================
    private Map<Long, Role> roleMap() {
        Map<Long, Role> m = new HashMap<>();
        roles.findAll().forEach(r -> m.put(r.getId(), r));
        return m;
    }

    private Map<Long, Department> deptMap() {
        Map<Long, Department> m = new HashMap<>();
        depts.findAll().forEach(d -> m.put(d.getId(), d));
        return m;
    }

    private String roleCode(Long id) { return id == null ? null : roles.findById(id).map(Role::getCode).orElse(null); }

    private static String req(Map<String, Object> b, String k) {
        String v = Maps.str(b, k);
        if (v == null || v.isBlank()) throw ApiException.bad("Thiếu trường " + k);
        return v;
    }
}
