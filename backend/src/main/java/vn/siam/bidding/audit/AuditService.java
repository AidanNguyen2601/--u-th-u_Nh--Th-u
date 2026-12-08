package vn.siam.bidding.audit;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;
import vn.siam.bidding.security.AuthUser;
import vn.siam.bidding.security.CurrentUser;

@Service
public class AuditService {
    private final AuditLogRepo repo;

    public AuditService(AuditLogRepo repo) { this.repo = repo; }

    public void log(String kind, String action, String target, String detail) {
        log(kind, action, target, detail, "INFO", null, null);
    }

    public void warn(String kind, String action, String target, String detail) {
        log(kind, action, target, detail, "WARN", null, null);
    }

    /** Ghi nhat ky trong giao dich rieng de khong mat khi nghiep vu bi rollback (vd: bi tu choi quyen). */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void log(String kind, String action, String target, String detail, String level, String before, String after) {
        AuthUser u = CurrentUser.orNull();
        logAs(u == null ? null : u.id(), u == null ? null : u.username(), u == null ? null : u.roleCode(),
                kind, action, target, detail, level, before, after);
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void logAs(Long uid, String username, String role, String kind, String action, String target, String detail,
                      String level, String before, String after) {
        AuditLog a = new AuditLog();
        a.setUserId(uid);
        a.setUsername(username);
        a.setRoleCode(role);
        a.setKind(kind);
        a.setAction(action);
        a.setTarget(target);
        a.setDetail(detail);
        a.setLevel(level);
        a.setIp(ip());
        a.setBeforeVal(before);
        a.setAfterVal(after);
        repo.save(a);
    }

    private static String ip() {
        var attrs = RequestContextHolder.getRequestAttributes();
        if (attrs instanceof ServletRequestAttributes s) {
            HttpServletRequest r = s.getRequest();
            String f = r.getHeader("X-Forwarded-For");
            return f != null && !f.isBlank() ? f.split(",")[0].trim() : r.getRemoteAddr();
        }
        return null;
    }
}
