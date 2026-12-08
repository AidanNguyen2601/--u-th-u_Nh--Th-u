package vn.siam.bidding.security;

import org.springframework.security.core.context.SecurityContextHolder;
import vn.siam.bidding.common.ApiException;

public final class CurrentUser {
    private CurrentUser() {}

    public static AuthUser get() {
        var a = SecurityContextHolder.getContext().getAuthentication();
        if (a != null && a.getPrincipal() instanceof AuthUser u) return u;
        throw ApiException.unauthorized("Phiên đăng nhập đã hết hạn");
    }

    public static AuthUser orNull() {
        var a = SecurityContextHolder.getContext().getAuthentication();
        return a != null && a.getPrincipal() instanceof AuthUser u ? u : null;
    }
}
