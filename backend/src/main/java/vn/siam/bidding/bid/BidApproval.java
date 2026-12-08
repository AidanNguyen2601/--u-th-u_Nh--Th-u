package vn.siam.bidding.bid;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.OffsetDateTime;

@Entity @Table(name = "bid_approval") @Getter @Setter
public class BidApproval {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private Long bidId;
    private int round = 1;
    private int level;
    private String approverRole;
    private Long approverId;
    /** WAITING | PENDING | APPROVED | RETURNED | SKIPPED */
    private String status;
    private String comment;
    private OffsetDateTime createdAt = OffsetDateTime.now();
    private OffsetDateTime activatedAt;
    private OffsetDateTime actedAt;
}
