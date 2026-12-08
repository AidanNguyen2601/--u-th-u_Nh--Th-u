package vn.siam.bidding.notification;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.OffsetDateTime;

@Entity @Table(name = "notification") @Getter @Setter
public class Notification {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private Long userId;
    private String title;
    private String body;
    private String link;
    private String tone = "info";
    @Column(name = "is_read") private boolean read;
    private OffsetDateTime createdAt = OffsetDateTime.now();
}
