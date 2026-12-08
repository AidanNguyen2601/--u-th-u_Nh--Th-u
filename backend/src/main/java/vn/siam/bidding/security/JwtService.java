package vn.siam.bidding.security;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.util.Date;

@Service
public class JwtService {
    private final SecretKey key;
    private final long ttlMinutes;

    public JwtService(@Value("${app.jwt.secret}") String secret, @Value("${app.jwt.ttl-minutes}") long ttlMinutes) {
        byte[] b = secret.getBytes(StandardCharsets.UTF_8);
        if (b.length < 32) throw new IllegalStateException("app.jwt.secret phai dai it nhat 32 ky tu");
        this.key = Keys.hmacShaKeyFor(b);
        this.ttlMinutes = ttlMinutes;
    }

    /** purpose: "access" (truy cap API) hoac "mfa" (buoc 2 dang nhap, song 5 phut) */
    public String create(Long userId, String purpose) {
        long ttl = "mfa".equals(purpose) ? 5 : ttlMinutes;
        Date now = new Date();
        return Jwts.builder().subject(String.valueOf(userId)).claim("p", purpose)
                .issuedAt(now).expiration(new Date(now.getTime() + ttl * 60_000)).signWith(key).compact();
    }

    /** Tra ve userId neu token hop le va dung muc dich; nguoc lai null. */
    public Long verify(String token, String purpose) {
        try {
            Claims c = Jwts.parser().verifyWith(key).build().parseSignedClaims(token).getPayload();
            if (!purpose.equals(c.get("p", String.class))) return null;
            return Long.parseLong(c.getSubject());
        } catch (Exception e) {
            return null;
        }
    }

    public long ttlMinutes() { return ttlMinutes; }
}
