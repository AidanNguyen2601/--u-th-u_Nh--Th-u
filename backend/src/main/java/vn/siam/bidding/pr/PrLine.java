package vn.siam.bidding.pr;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.math.BigDecimal;

@Entity @Table(name = "pr_line") @Getter @Setter
public class PrLine {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private Long prId;
    private int lineNo;
    private String itemCode;
    private String description;
    private String uom;
    private BigDecimal quantity = BigDecimal.ZERO;
    private BigDecimal unitPrice;
    private String costCenter;
}
