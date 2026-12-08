package vn.siam.bidding.iam;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.OffsetDateTime;

@Entity @Table(name = "app_user") @Getter @Setter
public class User {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private String username;
    private String passwordHash;
    private String fullName;
    private String email;
    private String phone;
    private Long departmentId;
    private Long roleId;
    /** ACTIVE | LOCKED | INACTIVE */
    private String status = "ACTIVE";
    private boolean mfaEnabled;
    private String mfaSecret;
    private int failedCount;
    private OffsetDateTime lockedUntil;
    private OffsetDateTime lastLoginAt;
    /** ghi de pham vi du lieu cua vai; null = theo vai */
    private String dataScope;
    private boolean mustChangePw;
    private String lang = "vi";
    private OffsetDateTime createdAt = OffsetDateTime.now();
    private OffsetDateTime updatedAt = OffsetDateTime.now();
}
