package vn.siam.bidding.iam;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

@Entity @Table(name = "report_def") @Getter @Setter
public class ReportDef {
    @Id private String code;
    private String name;
    private String description;
    private boolean hasSensitive;
    private int sort;
}
