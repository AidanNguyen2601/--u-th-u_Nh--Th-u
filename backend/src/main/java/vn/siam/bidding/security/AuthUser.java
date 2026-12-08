package vn.siam.bidding.security;

/** Nguoi dung dang dang nhap (lay tu JWT, nap lai tu CSDL moi yeu cau). */
public record AuthUser(Long id, String username, String fullName, Long roleId, String roleCode, Long departmentId) {
    public boolean is(String role) { return role.equals(roleCode); }
}
