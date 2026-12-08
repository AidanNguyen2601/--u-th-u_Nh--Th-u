package vn.siam.bidding.bid;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.OffsetDateTime;

@Entity @Table(name = "bid_activity") @Getter @Setter
public class BidActivity {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private Long bidId;
    private Long actorId;
    private String action;
    private String detail;
    private OffsetDateTime createdAt = OffsetDateTime.now();
}
