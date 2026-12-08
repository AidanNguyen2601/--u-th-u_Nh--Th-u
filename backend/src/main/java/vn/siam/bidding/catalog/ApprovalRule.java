package vn.siam.bidding.catalog;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.math.BigDecimal;

@Entity @Table(name = "approval_rule") @Getter @Setter
public class ApprovalRule {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private String label;
    private BigDecimal minValue = BigDecimal.ZERO;
    private BigDecimal maxValue;
    private String methodCode;
    @Column(name = "need_l2") private boolean needL2 = true;
    @Column(name = "need_l3") private boolean needL3;
    @Column(name = "need_l4") private boolean needL4;
    private int sort;
}
