package vn.siam.bidding.bid;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.Map;

@Entity @Table(name = "bid_unit_card") @Getter @Setter
public class BidUnitCard {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private Long bidId;
    /** rd | nm | vt */
    private String unit;
    /** CHUA | DANG | CHO | CHOT */
    private String status = "CHUA";
    private Long assigneeId;
    private OffsetDateTime requestedAt;
    private Long requestedBy;
    private LocalDate dueDate;
    private OffsetDateTime sentAt;
    @JdbcTypeCode(SqlTypes.JSON) @Column(columnDefinition = "jsonb") private Map<String, Object> result;
    private OffsetDateTime lockedAt;
    private Long lockedBy;
    private String note;
}
