package vn.siam.bidding.iam;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

@Entity @Table(name = "perm_resource") @Getter @Setter
public class PermResource {
    @Id private String code;
    /** AREA | PAGE */
    private String grp;
    private String label;
    private String hint;
    private boolean sensitive;
    private String lockedRoles = "";
    private int sort;

    public boolean lockedFor(String roleCode) {
        if (lockedRoles == null || lockedRoles.isBlank()) return false;
        for (String s : lockedRoles.split(",")) if (s.trim().equals(roleCode)) return true;
        return false;
    }
}
