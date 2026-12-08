package vn.siam.bidding.iam;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

@Entity @Table(name = "data_scope_filter") @Getter @Setter
public class DataScopeFilter {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    /** ROLE | USER */
    private String subjectType;
    private Long subjectId;
    /** REGION | INVESTOR | METHOD */
    private String dimension;
    private String valueCode;
}
