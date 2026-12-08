package vn.siam.bidding.iam;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.io.Serializable;

@Entity @Table(name = "role_report") @IdClass(RoleReport.Key.class) @Getter @Setter
public class RoleReport {
    @Id private Long roleId;
    @Id private String reportCode;
    /** NONE | VIEW | EXPORT */
    private String level = "NONE";

    @Getter @Setter
    public static class Key implements Serializable {
        private Long roleId;
        private String reportCode;
        public Key() {}
        @Override public boolean equals(Object o) { return o instanceof Key k && k.roleId.equals(roleId) && k.reportCode.equals(reportCode); }
        @Override public int hashCode() { return roleId.hashCode() * 31 + reportCode.hashCode(); }
    }
}
