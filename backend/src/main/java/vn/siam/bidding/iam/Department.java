package vn.siam.bidding.iam;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

@Entity @Table(name = "department") @Getter @Setter
public class Department {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private String code;
    private String name;
    private String headName;
    private String note;
    private boolean active = true;
}
