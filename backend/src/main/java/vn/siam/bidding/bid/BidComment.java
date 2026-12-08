package vn.siam.bidding.bid;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.OffsetDateTime;

@Entity @Table(name = "bid_comment") @Getter @Setter
public class BidComment {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private Long bidId;
    private Long authorId;
    private String text;
    private OffsetDateTime createdAt = OffsetDateTime.now();
}
