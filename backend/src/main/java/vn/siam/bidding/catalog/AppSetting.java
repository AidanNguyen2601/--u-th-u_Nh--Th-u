package vn.siam.bidding.catalog;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.util.Map;

@Entity @Table(name = "app_setting") @Getter @Setter
public class AppSetting {
    @Id @Column(name = "key") private String key;
    @JdbcTypeCode(SqlTypes.JSON) @Column(columnDefinition = "jsonb") private Map<String, Object> value;
}
