package vn.siam.bidding.seed;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.annotation.Order;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import vn.siam.bidding.iam.DataScopeFilter;
import vn.siam.bidding.iam.Repos.*;
import vn.siam.bidding.iam.User;

import java.time.OffsetDateTime;

/**
 * Tao tai khoan ban dau (lan chay dau tien, khi chua co nguoi dung nao).
 * Danh sach theo prototype; mat khau mac dinh = app.seed.default-password, bat buoc doi khi dang nhap lan dau voi tai khoan that.
 */
@Component
@Order(1)
public class UserSeeder implements ApplicationRunner {
    private static final Logger log = LoggerFactory.getLogger(UserSeeder.class);
    private final UserRepo users;
    private final RoleRepo roles;
    private final DepartmentRepo depts;
    private final DataScopeFilterRepo filters;
    private final PasswordEncoder encoder;
    private final String defaultPassword;

    public UserSeeder(UserRepo users, RoleRepo roles, DepartmentRepo depts, DataScopeFilterRepo filters, PasswordEncoder encoder,
                      @Value("${app.seed.default-password}") String defaultPassword) {
        this.users = users;
        this.roles = roles;
        this.depts = depts;
        this.filters = filters;
        this.encoder = encoder;
        this.defaultPassword = defaultPassword;
    }

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        if (users.count() > 0) return;
        String[][] rows = {
                // username, ho ten, phong ban, vai, trang thai, mfa
                {"nva", "Nguyễn Văn An", "BDT", "nv", "ACTIVE", "0"},
                {"ttb", "Trần Thị Bình", "BDT", "tb", "ACTIVE", "1"},
                {"pthuong", "Phạm Thị Hương", "BDT", "tb", "ACTIVE", "0"},
                {"ltngoc", "Lý Thị Ngọc", "BDT", "nv", "ACTIVE", "0"},
                {"bdhai", "Bùi Đức Hải", "BDT", "nv", "ACTIVE", "0"},
                {"ntoanh", "Nguyễn Thị Oanh", "BDT", "nv", "LOCKED", "0"},
                {"lvc", "Lê Văn Cường", "RD", "rd", "ACTIVE", "0"},
                {"vmkhoa", "Võ Minh Khoa", "RD", "rd", "ACTIVE", "0"},
                {"pvd", "Phạm Văn Dũng", "NM", "nm", "ACTIVE", "0"},
                {"dtha", "Đặng Thu Hà", "NM", "nm", "ACTIVE", "0"},
                {"hve", "Hoàng Văn Em", "VT", "vt", "ACTIVE", "0"},
                {"mqtuan", "Mai Quốc Tuấn", "VT", "vt", "INACTIVE", "0"},
                {"ptlan", "Phan Thị Lan", "MH", "mh", "ACTIVE", "0"},
                {"vtson", "Vũ Thanh Sơn", "QC", "qc", "ACTIVE", "0"},
                {"giamdoc", "Đỗ Hải Nam", "BGD", "gd", "ACTIVE", "1"},
                {"chutich", "Ngô Quang Phong", "HDQT", "ct", "ACTIVE", "1"},
                {"tcminh", "Trịnh Công Minh", "CNTT", "it", "ACTIVE", "1"},
        };
        String hash = encoder.encode(defaultPassword);
        for (String[] r : rows) {
            User u = new User();
            u.setUsername(r[0]);
            u.setFullName(r[1]);
            u.setEmail(r[0] + "@siam-demo.vn");
            u.setDepartmentId(depts.findByCode(r[2]).orElseThrow().getId());
            u.setRoleId(roles.findByCode(r[3]).orElseThrow().getId());
            u.setStatus(r[4]);
            u.setMfaEnabled("1".equals(r[5]));
            u.setPasswordHash(hash);
            if ("LOCKED".equals(r[4])) u.setFailedCount(5);
            u.setCreatedAt(OffsetDateTime.now());
            users.save(u);
        }
        // Minh hoa vung du lieu: Bui Duc Hai chi thay goi minh phu trach; Dang Thu Ha (Nha may) chi thay vung nuoi A, B, C
        users.findByUsernameIgnoreCase("bdhai").ifPresent(u -> u.setDataScope("OWN"));
        users.findByUsernameIgnoreCase("dtha").ifPresent(u -> {
            for (String code : new String[]{"VN-A", "VN-B", "VN-C"}) {
                DataScopeFilter f = new DataScopeFilter();
                f.setSubjectType("USER");
                f.setSubjectId(u.getId());
                f.setDimension("REGION");
                f.setValueCode(code);
                filters.save(f);
            }
        });
        log.info("Da tao {} tai khoan mau. Mat khau mac dinh lay tu app.seed.default-password", rows.length);
    }
}
