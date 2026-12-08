package vn.siam.bidding.bid;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;

@Entity @Table(name = "bid_cost") @Getter @Setter
public class BidCost {
    @Id private Long bidId;
    @JdbcTypeCode(SqlTypes.JSON) @Column(columnDefinition = "jsonb") private List<Map<String, Object>> rows;
    /** DANG | CHO | XACNHAN */
    private String status = "DANG";
    private Integer priceVersion;
    private String explanation;
    private Long confirmedBy;
    private OffsetDateTime confirmedAt;
    private OffsetDateTime updatedAt = OffsetDateTime.now();
}
