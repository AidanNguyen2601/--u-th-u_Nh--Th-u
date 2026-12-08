package vn.siam.bidding.library;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDate;
import java.time.OffsetDateTime;

@Entity @Table(name = "capability_doc") @Getter @Setter
public class CapabilityDoc {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private String code;
    private String name;
    private String category;
    private String issuer;
    private LocalDate issuedAt;
    private LocalDate expiryDate;
    private String note;
    private String filePath;
    private Long updatedBy;
    private OffsetDateTime updatedAt = OffsetDateTime.now();
}
