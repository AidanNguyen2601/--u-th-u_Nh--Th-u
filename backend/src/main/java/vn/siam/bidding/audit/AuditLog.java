package vn.siam.bidding.audit;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.OffsetDateTime;

@Entity @Table(name = "audit_log") @Getter @Setter
public class AuditLog {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private OffsetDateTime at = OffsetDateTime.now();
    private Long userId;
    private String username;
    private String roleCode;
    /** SYS | PRICE | PERM | DATA | REPORT */
    private String kind;
    private String action;
    private String target;
    private String detail;
    private String level = "INFO";
    private String ip;
    private String beforeVal;
    private String afterVal;
}
