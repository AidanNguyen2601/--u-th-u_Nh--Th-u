package vn.siam.bidding.catalog;

import org.springframework.web.bind.annotation.*;
import vn.siam.bidding.catalog.CatalogRepos.CatalogItemRepo;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.iam.Repos.RoleRepo;
import vn.siam.bidding.iam.Repos.UserRepo;
import vn.siam.bidding.iam.Role;
import vn.siam.bidding.security.CurrentUser;

import java.util.*;

/** Danh muc dung chung (doc) va tra cuu nguoi dung de chon nguoi phu trach. */
@RestController
@RequestMapping("/api")
public class CatalogController {
    private static final List<String> TYPES = List.of("METHOD", "INVESTOR", "REGION", "PRODUCT", "COST", "REASON", "CAP_CATEGORY");
    private final CatalogItemRepo items;
    private final UserRepo users;
    private final RoleRepo roles;
    private final RefData ref;

    public CatalogController(CatalogItemRepo items, UserRepo users, RoleRepo roles, RefData ref) {
        this.items = items;
        this.users = users;
        this.roles = roles;
        this.ref = ref;
    }

    @GetMapping("/catalog")
    public Map<String, Object> all() {
        CurrentUser.get();
        Map<String, Object> m = new LinkedHashMap<>();
        for (String t : TYPES)
            m.put(t, items.findByTypeOrderBySortAsc(t).stream().filter(i -> !i.isHidden()).map(i -> Maps.of("code", i.getCode(), "name", i.getName())).toList());
        m.put("screening", ref.setting("screening"));
        m.put("hq", ref.setting("hq"));
        return m;
    }

    /** Nguoi dung dang hoat dong (chi ten, vai, phong ban) de chon nguoi nhan viec */
    @GetMapping("/lookup/users")
    public List<Map<String, Object>> lookup(@RequestParam(required = false) String role) {
        CurrentUser.get();
        Map<Long, Role> rm = new HashMap<>();
        roles.findAll().forEach(r -> rm.put(r.getId(), r));
        return users.findAllByOrderByFullNameAsc().stream().filter(u -> "ACTIVE".equals(u.getStatus()))
                .filter(u -> role == null || role.isBlank() || role.equals(rm.get(u.getRoleId()).getCode()))
                .map(u -> Maps.of("id", u.getId(), "fullName", u.getFullName(), "roleCode", rm.get(u.getRoleId()).getCode(),
                        "roleName", rm.get(u.getRoleId()).getName(), "department", ref.deptName(u.getDepartmentId()))).toList();
    }
}
