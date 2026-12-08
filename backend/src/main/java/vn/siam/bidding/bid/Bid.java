package vn.siam.bidding.bid;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.Map;

@Entity @Table(name = "bid") @Getter @Setter
public class Bid {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private String code;
    private String name;
    private String productCode;
    private Integer quantity;
    private String investorCode;
    private String methodCode;
    private String regionCode;
    private BigDecimal estValue = BigDecimal.ZERO;
    private LocalDate submitDeadline;
    private int stage = 1;
    private String subStatus = "g1-moi";
    /** DANG | TRUNG | TRUOT | DONG */
    private String status = "DANG";
    private Long ownerId;
    private Long departmentId;
    private LocalDate stageDue;
    private String reason;
    @JdbcTypeCode(SqlTypes.JSON) @Column(columnDefinition = "jsonb") private Map<String, Object> screening;
    @JdbcTypeCode(SqlTypes.JSON) @Column(columnDefinition = "jsonb") private Map<String, Object> result;
    @JdbcTypeCode(SqlTypes.JSON) @Column(columnDefinition = "jsonb") private Map<String, Object> analysis;
    private boolean planConfirmed;
    private Long createdBy;
    private OffsetDateTime createdAt = OffsetDateTime.now();
    private OffsetDateTime updatedAt = OffsetDateTime.now();

    /** Goi con viec phai xu ly */
    public boolean isActive() {
        return "DANG".equals(status) || ("TRUNG".equals(status) && !"g5-xong".equals(subStatus))
                || ("TRUOT".equals(status) && "truot-cho".equals(subStatus));
    }
}
