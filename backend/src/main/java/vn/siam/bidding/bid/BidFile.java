package vn.siam.bidding.bid;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.OffsetDateTime;

@Entity @Table(name = "bid_file") @Getter @Setter
public class BidFile {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private Long bidId;
    private String area;
    private String fileName;
    private String contentType;
    private long sizeBytes;
    private String storagePath;
    private int version = 1;
    private Long uploadedBy;
    private OffsetDateTime uploadedAt = OffsetDateTime.now();
}
