package vn.siam.bidding.catalog;

import org.springframework.stereotype.Service;
import vn.siam.bidding.catalog.CatalogRepos.AppSettingRepo;
import vn.siam.bidding.catalog.CatalogRepos.CatalogItemRepo;
import vn.siam.bidding.iam.Repos.DepartmentRepo;
import vn.siam.bidding.iam.Repos.RoleRepo;
import vn.siam.bidding.iam.Repos.UserRepo;
import vn.siam.bidding.iam.User;

import java.math.BigDecimal;
import java.util.*;

/** Tra cuu ten danh muc, nguoi dung, cau hinh (dung chung cho cac dich vu). */
@Service
public class RefData {
    private final CatalogItemRepo items;
    private final AppSettingRepo settings;
    private final UserRepo users;
    private final RoleRepo roles;
    private final DepartmentRepo depts;

    public RefData(CatalogItemRepo items, AppSettingRepo settings, UserRepo users, RoleRepo roles, DepartmentRepo depts) {
        this.items = items;
        this.settings = settings;
        this.users = users;
        this.roles = roles;
        this.depts = depts;
    }

    public String name(String type, String code) {
        if (code == null) return null;
        return items.findByTypeAndCode(type, code).map(CatalogItem::getName).orElse(code);
    }

    public Map<String, String> names(String type) {
        Map<String, String> m = new LinkedHashMap<>();
        items.findByTypeOrderBySortAsc(type).forEach(i -> m.put(i.getCode(), i.getName()));
        return m;
    }

    public Map<Long, User> userMap() {
        Map<Long, User> m = new HashMap<>();
        users.findAll().forEach(u -> m.put(u.getId(), u));
        return m;
    }

    public String userName(Long id) {
        return id == null ? null : users.findById(id).map(User::getFullName).orElse(null);
    }

    public String roleCodeOf(Long userId) {
        return userId == null ? null : users.findById(userId).flatMap(u -> roles.findById(u.getRoleId())).map(r -> r.getCode()).orElse(null);
    }

    public String deptName(Long id) {
        return id == null ? null : depts.findById(id).map(d -> d.getName()).orElse(null);
    }

    /** Nguoi dung dang hoat dong dau tien cua vai (uu tien cung phong ban) */
    public Long firstUserOfRole(String roleCode, Long preferDept) {
        var r = roles.findByCode(roleCode);
        if (r.isEmpty()) return null;
        List<User> us = users.findByRoleIdAndStatus(r.get().getId(), "ACTIVE");
        return us.stream().filter(u -> Objects.equals(u.getDepartmentId(), preferDept)).findFirst()
                .or(() -> us.stream().min(Comparator.comparing(User::getId))).map(User::getId).orElse(null);
    }

    public List<Long> usersOfRole(String roleCode) {
        return roles.findByCode(roleCode).map(r -> users.findByRoleIdAndStatus(r.getId(), "ACTIVE").stream().map(User::getId).toList())
                .orElse(List.of());
    }

    public Map<String, Object> setting(String key) {
        return settings.findById(key).map(AppSetting::getValue).orElse(Map.of());
    }

    public int sla(String stageKey, int def) {
        Object v = setting("sla").get(stageKey);
        return v instanceof Number n ? n.intValue() : def;
    }

    public BigDecimal hqMin() {
        Object v = setting("hq").get("min");
        return v == null ? new BigDecimal("12") : new BigDecimal(v.toString());
    }

    public BigDecimal hqBuf() {
        Object v = setting("hq").get("buf");
        return v == null ? new BigDecimal("2") : new BigDecimal(v.toString());
    }
}
