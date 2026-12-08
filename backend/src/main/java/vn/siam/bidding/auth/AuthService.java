package vn.siam.bidding.auth;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.siam.bidding.audit.AuditService;
import vn.siam.bidding.catalog.RefData;
import vn.siam.bidding.common.ApiException;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.iam.ReportDef;
import vn.siam.bidding.iam.Repos.*;
import vn.siam.bidding.iam.Role;
import vn.siam.bidding.iam.User;
import vn.siam.bidding.security.*;
import vn.siam.bidding.security.AccessService.Level;

import java.time.OffsetDateTime;
import java.util.*;

@Service
public class AuthService {
    private final UserRepo users;
    private final RoleRepo roles;
    private final ReportDefRepo reportDefs;
    private final PermResourceRepo resources;
    private final PasswordEncoder encoder;
    private final JwtService jwt;
    private final AccessService access;
    private final AuditService audit;
    private final RefData ref;
    private final String demoCode;

    public AuthService(UserRepo users, RoleRepo roles, ReportDefRepo reportDefs, PermResourceRepo resources, PasswordEncoder encoder,
                       JwtService jwt, AccessService access, AuditService audit, RefData ref, @Value("${app.mfa.demo-code:}") String demoCode) {
        this.users = users;
        this.roles = roles;
        this.reportDefs = reportDefs;
        this.resources = resources;
        this.encoder = encoder;
        this.jwt = jwt;
        this.access = access;
        this.audit = audit;
        this.ref = ref;
        this.demoCode = demoCode;
    }

    @Transactional(noRollbackFor = ApiException.class)
    public Map<String, Object> login(String username, String password) {
        User u = users.findByUsernameIgnoreCase(username == null ? "" : username.trim()).orElse(null);
        if (u == null) {
            audit.logAs(null, username, null, "SYS", "Đăng nhập", username, "Sai tên đăng nhập", "WARN", null, null);
            throw ApiException.unauthorized("Tên đăng nhập hoặc mật khẩu không đúng");
        }
        if ("INACTIVE".equals(u.getStatus())) throw ApiException.unauthorized("Tài khoản đã ngừng hoạt động, liên hệ Quản trị IT");
        if ("LOCKED".equals(u.getStatus())) {
            if (u.getLockedUntil() != null && u.getLockedUntil().isBefore(OffsetDateTime.now())) {
                u.setStatus("ACTIVE");
                u.setFailedCount(0);
                u.setLockedUntil(null);
            } else {
                throw ApiException.unauthorized("Tài khoản đang bị khóa" + (u.getLockedUntil() != null ? " tạm thời, thử lại sau" : ", liên hệ Quản trị IT"));
            }
        }
        if (u.getPasswordHash() == null || !encoder.matches(password == null ? "" : password, u.getPasswordHash())) {
            int max = num(ref.setting("security").get("maxFail"), 5);
            int lockMin = num(ref.setting("security").get("lockMin"), 15);
            u.setFailedCount(u.getFailedCount() + 1);
            String detail = "Sai mật khẩu lần " + u.getFailedCount();
            if (u.getFailedCount() >= max) {
                u.setStatus("LOCKED");
                u.setLockedUntil(OffsetDateTime.now().plusMinutes(lockMin));
                detail = "Đăng nhập sai " + max + " lần liên tiếp, khóa tạm " + lockMin + " phút";
            }
            audit.logAs(u.getId(), u.getUsername(), null, "SYS", "Đăng nhập", u.getUsername(), detail, "WARN", null, null);
            throw ApiException.unauthorized("Tên đăng nhập hoặc mật khẩu không đúng");
        }
        u.setFailedCount(0);
        if (u.isMfaEnabled()) return Maps.of("mfaRequired", true, "mfaToken", jwt.create(u.getId(), "mfa"));
        return issue(u, false);
    }

    @Transactional
    public Map<String, Object> verifyMfa(String mfaToken, String code) {
        Long uid = jwt.verify(mfaToken, "mfa");
        if (uid == null) throw ApiException.unauthorized("Phiên xác thực đã hết hạn, đăng nhập lại");
        User u = users.findById(uid).orElseThrow();
        boolean ok = Totp.verify(u.getMfaSecret(), code) || (!demoCode.isBlank() && demoCode.equals(code));
        if (!ok) {
            audit.logAs(u.getId(), u.getUsername(), null, "SYS", "Đăng nhập", u.getUsername(), "Sai mã xác thực hai lớp", "WARN", null, null);
            throw ApiException.unauthorized("Mã xác thực không đúng");
        }
        return issue(u, true);
    }

    private Map<String, Object> issue(User u, boolean mfa) {
        u.setLastLoginAt(OffsetDateTime.now());
        String role = roles.findById(u.getRoleId()).map(Role::getCode).orElse(null);
        audit.logAs(u.getId(), u.getUsername(), role, "SYS", "Đăng nhập", "—", "Đăng nhập thành công" + (mfa ? " (MFA)" : ""), "INFO", null, null);
        return Maps.of("token", jwt.create(u.getId(), "access"), "expiresInMinutes", jwt.ttlMinutes(), "mustChangePassword", u.isMustChangePw());
    }

    /** Ho so nguoi dung + quyen da tinh san de app ve menu, an/hien khu */
    public Map<String, Object> me(AuthUser au) {
        User u = users.findById(au.id()).orElseThrow();
        Role r = roles.findById(u.getRoleId()).orElseThrow();
        Map<String, String> perms = new LinkedHashMap<>();
        Map<String, Boolean> ownOnly = new LinkedHashMap<>();
        resources.findAllByOrderBySortAsc().forEach(res -> {
            var p = access.perms(r.getId()).get(res.getCode());
            perms.put(res.getCode(), p == null ? "NONE" : p.level().name());
            if (p != null && p.ownOnly()) ownOnly.put(res.getCode(), true);
        });
        List<Map<String, Object>> reports = new ArrayList<>();
        for (ReportDef d : reportDefs.findAllByOrderBySortAsc()) {
            String l = access.reportLevel(au, d.getCode());
            if (!"NONE".equals(l)) reports.add(Maps.of("code", d.getCode(), "name", d.getName(), "description", d.getDescription(), "level", l));
        }
        List<String> menu = new ArrayList<>();
        if (access.can(au, "p-bids", Level.VIEW)) menu.add("dashboard");
        if (access.can(au, "p-tasks", Level.VIEW)) menu.add("tasks");
        if (access.can(au, "p-bids", Level.VIEW)) menu.add("bids");
        if (access.can(au, "p-approvals", Level.VIEW)) menu.add("approvals");
        if (access.can(au, "p-pr", Level.VIEW)) menu.add("pr");
        if (access.can(au, "p-library", Level.VIEW)) menu.add("library");
        if (!reports.isEmpty()) menu.add("reports");
        if (access.can(au, "p-admin", Level.EDIT)) menu.add("admin");
        var scope = access.scope(au);
        return Maps.of(
                "id", u.getId(), "username", u.getUsername(), "fullName", u.getFullName(), "email", u.getEmail(), "phone", u.getPhone(),
                "department", ref.deptName(u.getDepartmentId()), "departmentId", u.getDepartmentId(),
                "role", Maps.of("id", r.getId(), "code", r.getCode(), "name", r.getName()),
                "homeRoute", r.getHomeRoute(), "mfaEnabled", u.isMfaEnabled(), "mustChangePassword", u.isMustChangePw(), "lang", u.getLang(),
                "lastLoginAt", u.getLastLoginAt(),
                "permissions", perms, "ownOnly", ownOnly, "reports", reports, "menu", menu,
                "dataScope", Maps.of("type", scope.type(), "regions", scope.regions(), "investors", scope.investors(), "methods", scope.methods()),
                "canCreateBid", access.can(au, "p-bids", Level.EDIT));
    }

    @Transactional
    public void changePassword(AuthUser au, String oldPw, String newPw) {
        User u = users.findById(au.id()).orElseThrow();
        if (!encoder.matches(oldPw == null ? "" : oldPw, u.getPasswordHash())) throw ApiException.bad("Mật khẩu hiện tại không đúng");
        validatePassword(newPw);
        u.setPasswordHash(encoder.encode(newPw));
        u.setMustChangePw(false);
        u.setUpdatedAt(OffsetDateTime.now());
        audit.log("SYS", "Đổi mật khẩu", u.getUsername(), "Người dùng tự đổi mật khẩu");
    }

    public static void validatePassword(String pw) {
        if (pw == null || pw.length() < 8 || !pw.matches(".*[A-Za-z].*") || !pw.matches(".*\\d.*"))
            throw ApiException.bad("Mật khẩu mới cần ít nhất 8 ký tự, có cả chữ và số");
    }

    @Transactional
    public Map<String, Object> mfaSetup(AuthUser au) {
        User u = users.findById(au.id()).orElseThrow();
        u.setMfaSecret(Totp.newSecret());
        String uri = "otpauth://totp/SiamBidding:" + u.getUsername() + "?secret=" + u.getMfaSecret() + "&issuer=SiamBidding";
        return Maps.of("secret", u.getMfaSecret(), "otpauthUri", uri);
    }

    @Transactional
    public void mfaEnable(AuthUser au, String code, boolean enable) {
        User u = users.findById(au.id()).orElseThrow();
        if (enable) {
            if (!Totp.verify(u.getMfaSecret(), code) && !(demoCode != null && !demoCode.isBlank() && demoCode.equals(code)))
                throw ApiException.bad("Mã xác thực không đúng");
            u.setMfaEnabled(true);
        } else {
            u.setMfaEnabled(false);
        }
        audit.log("SYS", enable ? "Bật MFA" : "Tắt MFA", u.getUsername(), null);
    }

    private static int num(Object v, int def) { return v instanceof Number n ? n.intValue() : def; }
}
