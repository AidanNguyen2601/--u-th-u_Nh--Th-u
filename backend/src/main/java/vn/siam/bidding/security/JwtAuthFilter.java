package vn.siam.bidding.security;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;
import vn.siam.bidding.iam.Repos.RoleRepo;
import vn.siam.bidding.iam.Repos.UserRepo;

import java.io.IOException;
import java.util.List;

@Component
public class JwtAuthFilter extends OncePerRequestFilter {
    private final JwtService jwt;
    private final UserRepo users;
    private final RoleRepo roles;

    public JwtAuthFilter(JwtService jwt, UserRepo users, RoleRepo roles) {
        this.jwt = jwt;
        this.users = users;
        this.roles = roles;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest req, HttpServletResponse res, FilterChain chain) throws ServletException, IOException {
        String h = req.getHeader("Authorization");
        String token = h != null && h.startsWith("Bearer ") ? h.substring(7) : req.getParameter("access_token");
        if (token != null) {
            Long uid = jwt.verify(token, "access");
            if (uid != null) {
                users.findById(uid).filter(u -> "ACTIVE".equals(u.getStatus())).ifPresent(u -> {
                    String rc = roles.findById(u.getRoleId()).map(r -> r.getCode()).orElse("?");
                    AuthUser au = new AuthUser(u.getId(), u.getUsername(), u.getFullName(), u.getRoleId(), rc, u.getDepartmentId());
                    var auth = new UsernamePasswordAuthenticationToken(au, null, List.of(new SimpleGrantedAuthority("ROLE_" + rc.toUpperCase())));
                    SecurityContextHolder.getContext().setAuthentication(auth);
                });
            }
        }
        chain.doFilter(req, res);
    }
}
