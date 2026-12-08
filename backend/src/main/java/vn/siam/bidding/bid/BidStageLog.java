package vn.siam.bidding.bid;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.OffsetDateTime;

@Entity @Table(name = "bid_stage_log") @Getter @Setter
public class BidStageLog {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private Long bidId;
    private int stage;
    private OffsetDateTime enteredAt = OffsetDateTime.now();
    private OffsetDateTime leftAt;
}
