package vn.siam.bidding.iam;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

@Entity @Table(name = "app_role") @Getter @Setter
public class Role {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private String code;
    private String name;
    private String description;
    @Column(name = "system") private boolean system;
    /** ALL | DEPT | OWN | NONE */
    private String dataScope = "ALL";
    private String homeRoute = "tasks";
    private int sort;
}
