package vn.siam.bidding.security;

import org.springframework.stereotype.Service;
import vn.siam.bidding.bid.Bid;
import vn.siam.bidding.bid.BidRepos.BidRepo;
import vn.siam.bidding.common.ApiException;
import vn.siam.bidding.iam.*;
import vn.siam.bidding.iam.Repos.*;

import java.util.*;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Phan quyen 3 lop:
 *  1) Chuc nang: vai x khu/trang -> NONE / VIEW / EDIT (co co "chi goi minh tham gia").
 *  2) Vung du lieu: pham vi ALL / DEPT / OWN / NONE (vai hoac ghi de theo nguoi) + loc theo vung nuoi, chu dau tu, hinh thuc.
 *  3) Bao cao: vai x bao cao -> NONE / VIEW / EXPORT.
 */
@Service
public class AccessService {
    public enum Level { NONE, VIEW, EDIT;
        public boolean atLeast(Level o) { return ordinal() >= o.ordinal(); }
        public static Level of(String s) { return s == null ? NONE : Level.valueOf(s); }
    }

    public record Perm(Level level, boolean ownOnly) {}

    /** Pham vi du lieu hieu luc cua nguoi dung */
    public record Scope(String type, Set<String> regions, Set<String> investors, Set<String> methods) {
        public boolean matchesFilters(Bid b) {
            return (regions.isEmpty() || regions.contains(b.getRegionCode()))
                    && (investors.isEmpty() || investors.contains(b.getInvestorCode()))
                    && (methods.isEmpty() || methods.contains(b.getMethodCode()));
        }
    }

    private final RolePermissionRepo rolePerms;
    private final RoleReportRepo roleReports;
    private final RoleRepo roles;
    private final UserRepo users;
    private final DataScopeFilterRepo filters;
    private final BidRepo bids;
    private final Map<Long, Map<String, Perm>> permCache = new ConcurrentHashMap<>();
    private final Map<Long, Map<String, String>> reportCache = new ConcurrentHashMap<>();

    public AccessService(RolePermissionRepo rolePerms, RoleReportRepo roleReports, RoleRepo roles, UserRepo users,
                         DataScopeFilterRepo filters, BidRepo bids) {
        this.rolePerms = rolePerms;
        this.roleReports = roleReports;
        this.roles = roles;
        this.users = users;
        this.filters = filters;
        this.bids = bids;
    }

    public void invalidate() {
        permCache.clear();
        reportCache.clear();
    }

    // ---------------- Lop 1: chuc nang ----------------
    public Map<String, Perm> perms(Long roleId) {
        return permCache.computeIfAbsent(roleId, id -> {
            Map<String, Perm> m = new HashMap<>();
            rolePerms.findByRoleId(id).forEach(p -> m.put(p.getResourceCode(), new Perm(Level.of(p.getLevel()), p.isOwnOnly())));
            return m;
        });
    }

    public Level level(AuthUser u, String resource) {
        Perm p = perms(u.roleId()).get(resource);
        return p == null ? Level.NONE : p.level();
    }

    public boolean can(AuthUser u, String resource, Level min) { return level(u, resource).atLeast(min); }

    public void require(AuthUser u, String resource, Level min) {
        if (!can(u, resource, min)) throw ApiException.forbidden("Bạn chưa có quyền " + (min == Level.EDIT ? "sửa" : "xem") + " mục này");
    }

    // ---------------- Lop 2: vung du lieu ----------------
    public Scope scope(AuthUser u) {
        User user = users.findById(u.id()).orElseThrow();
        Role role = roles.findById(u.roleId()).orElseThrow();
        String type = user.getDataScope() != null ? user.getDataScope() : role.getDataScope();
        List<DataScopeFilter> fs = filters.findBySubjectTypeAndSubjectId("USER", u.id());
        if (fs.isEmpty()) fs = filters.findBySubjectTypeAndSubjectId("ROLE", u.roleId());
        Set<String> rg = new HashSet<>(), inv = new HashSet<>(), mt = new HashSet<>();
        for (DataScopeFilter f : fs) {
            switch (f.getDimension()) {
                case "REGION" -> rg.add(f.getValueCode());
                case "INVESTOR" -> inv.add(f.getValueCode());
                case "METHOD" -> mt.add(f.getValueCode());
                default -> { }
            }
        }
        return new Scope(type, rg, inv, mt);
    }

    public Set<Long> participating(AuthUser u) { return new HashSet<>(bids.participatingBidIds(u.id())); }

    /** Kiem tra 1 goi co thuoc vung du lieu cua nguoi dung khong */
    public boolean inScope(AuthUser u, Bid b, Scope s, Set<Long> mine) {
        if (mine.contains(b.getId())) return true;               // goi minh tham gia luon thay
        if (!s.matchesFilters(b)) return false;
        return switch (s.type()) {
            case "ALL" -> true;
            case "DEPT" -> Objects.equals(b.getDepartmentId(), u.departmentId());
            default -> false;                                    // OWN, NONE
        };
    }

    /** Ngu canh quyen de tinh nhieu goi mot luc */
    public Ctx ctx(AuthUser u) { return new Ctx(u, scope(u), participating(u)); }

    public final class Ctx {
        public final AuthUser user;
        public final Scope scope;
        public final Set<Long> mine;

        Ctx(AuthUser user, Scope scope, Set<Long> mine) {
            this.user = user;
            this.scope = scope;
            this.mine = mine;
        }

        public boolean sees(Bid b) {
            return can(user, "p-bids", Level.VIEW) && inScope(user, b, scope, mine)
                    || mine.contains(b.getId()) && !"NONE".equals(scope.type());
        }

        public boolean isMine(Bid b) { return mine.contains(b.getId()); }

        /** Quyen tren mot khu cua mot goi cu the (gop chuc nang + du lieu + co "chi goi minh") */
        public Level area(Bid b, String area) {
            if (!sees(b)) return Level.NONE;
            Perm p = perms(user.roleId()).get(area);
            if (p == null) return Level.NONE;
            if (p.ownOnly() && !mine.contains(b.getId())) return Level.NONE;
            return p.level();
        }

        public void requireArea(Bid b, String area, Level min) {
            if (!area(b, area).atLeast(min))
                throw ApiException.forbidden("Giới hạn theo quyền: bạn chưa có quyền " + (min == Level.EDIT ? "sửa" : "xem") + " khu này của gói");
        }

        public void requireSees(Bid b) {
            if (!sees(b)) throw ApiException.forbidden("Gói thầu nằm ngoài vùng dữ liệu của bạn");
        }
    }

    // ---------------- Lop 3: bao cao ----------------
    public Map<String, String> reports(Long roleId) {
        return reportCache.computeIfAbsent(roleId, id -> {
            Map<String, String> m = new HashMap<>();
            roleReports.findByRoleId(id).forEach(r -> m.put(r.getReportCode(), r.getLevel()));
            return m;
        });
    }

    public String reportLevel(AuthUser u, String code) { return reports(u.roleId()).getOrDefault(code, "NONE"); }

    public void requireReport(AuthUser u, String code, boolean export) {
        String l = reportLevel(u, code);
        if ("NONE".equals(l) || (export && !"EXPORT".equals(l)))
            throw ApiException.forbidden(export ? "Bạn chưa có quyền xuất báo cáo này" : "Bạn chưa có quyền xem báo cáo này");
    }
}
