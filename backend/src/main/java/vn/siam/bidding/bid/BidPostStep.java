package vn.siam.bidding.bid;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.OffsetDateTime;
import java.util.Map;

@Entity @Table(name = "bid_post_step") @Getter @Setter
public class BidPostStep {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private Long bidId;
    private String stepCode;
    /** TODO | DOING | DONE */
    private String status = "TODO";
    @JdbcTypeCode(SqlTypes.JSON) @Column(columnDefinition = "jsonb") private Map<String, Object> data;
    private Long doneBy;
    private OffsetDateTime doneAt;
}
