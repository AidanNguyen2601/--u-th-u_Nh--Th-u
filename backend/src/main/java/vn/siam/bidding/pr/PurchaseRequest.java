package vn.siam.bidding.pr;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDate;
import java.time.OffsetDateTime;

@Entity @Table(name = "purchase_request") @Getter @Setter
public class PurchaseRequest {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private String code;
    private Long bidId;
    private String name;
    /** NHAP | DA_GUI | DA_DUYET | LOI | TU_CHOI */
    private String status = "NHAP";
    private LocalDate needBy;
    private String oracleRef;
    private String errorMsg;
    private Long createdBy;
    private OffsetDateTime createdAt = OffsetDateTime.now();
    private OffsetDateTime updatedAt = OffsetDateTime.now();
    private OffsetDateTime exportedAt;
}
