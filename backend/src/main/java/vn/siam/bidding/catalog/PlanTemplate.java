package vn.siam.bidding.catalog;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;


@Entity @Table(name = "plan_template") @Getter @Setter
public class PlanTemplate {
    @Id private String code;
    private String parentCode;
    private String name;
    private int stage;
    private Integer offsetDays;
    private String area;
    private String roleCode;
    private boolean required;
    private String dependsOn = "";
    private int sort;
    private boolean active = true;
}
