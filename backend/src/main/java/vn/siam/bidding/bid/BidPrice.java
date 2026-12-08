package vn.siam.bidding.bid;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;

@Entity @Table(name = "bid_price") @Getter @Setter
public class BidPrice {
    @Id private Long bidId;
    private int version = 1;
    private BigDecimal total = BigDecimal.ZERO;
    @JdbcTypeCode(SqlTypes.JSON) @Column(columnDefinition = "jsonb") private List<Map<String, Object>> items;
    private boolean locked;
    private Long updatedBy;
    private OffsetDateTime updatedAt = OffsetDateTime.now();
}
