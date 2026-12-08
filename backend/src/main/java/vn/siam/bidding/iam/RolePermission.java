package vn.siam.bidding.iam;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.io.Serializable;

@Entity @Table(name = "role_permission") @IdClass(RolePermission.Key.class) @Getter @Setter
public class RolePermission {
    @Id private Long roleId;
    @Id private String resourceCode;
    /** NONE | VIEW | EDIT */
    private String level = "NONE";
    private boolean ownOnly;

    @Getter @Setter
    public static class Key implements Serializable {
        private Long roleId;
        private String resourceCode;
        public Key() {}
        public Key(Long r, String c) { roleId = r; resourceCode = c; }
        @Override public boolean equals(Object o) { return o instanceof Key k && k.roleId.equals(roleId) && k.resourceCode.equals(resourceCode); }
        @Override public int hashCode() { return roleId.hashCode() * 31 + resourceCode.hashCode(); }
    }
}
