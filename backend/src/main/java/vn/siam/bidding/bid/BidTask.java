package vn.siam.bidding.bid;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.LocalDate;
import java.time.OffsetDateTime;

@Entity @Table(name = "bid_task") @Getter @Setter
public class BidTask {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private Long bidId;
    private String code;
    private String parentCode;
    private String name;
    private int stage;
    private String area;
    private String roleCode;
    private Long assigneeId;
    private LocalDate dueDate;
    /** TODO | DOING | DONE | BLOCKED | SKIPPED */
    private String status = "TODO";
    private boolean required;
    private String dependsOn = "";
    private String note;
    private Long doneBy;
    private OffsetDateTime doneAt;
    private int sort;

    public boolean isOpen() { return !"DONE".equals(status) && !"SKIPPED".equals(status); }
}
