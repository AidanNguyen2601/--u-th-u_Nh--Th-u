package vn.siam.bidding.iam;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;

import java.util.List;
import java.util.Optional;

public final class Repos {
    private Repos() {}

    public interface UserRepo extends JpaRepository<User, Long> {
        Optional<User> findByUsernameIgnoreCase(String username);
        List<User> findByRoleIdAndStatus(Long roleId, String status);
        List<User> findAllByOrderByFullNameAsc();
    }

    public interface RoleRepo extends JpaRepository<Role, Long> {
        Optional<Role> findByCode(String code);
        List<Role> findAllByOrderBySortAsc();
    }

    public interface DepartmentRepo extends JpaRepository<Department, Long> {
        Optional<Department> findByCode(String code);
    }

    public interface PermResourceRepo extends JpaRepository<PermResource, String> {
        List<PermResource> findAllByOrderBySortAsc();
    }

    public interface RolePermissionRepo extends JpaRepository<RolePermission, RolePermission.Key> {
        List<RolePermission> findByRoleId(Long roleId);
    }

    public interface DataScopeFilterRepo extends JpaRepository<DataScopeFilter, Long> {
        List<DataScopeFilter> findBySubjectTypeAndSubjectId(String type, Long id);
        @Modifying @Query("delete from DataScopeFilter f where f.subjectType = ?1 and f.subjectId = ?2")
        void deleteSubject(String type, Long id);
    }

    public interface ReportDefRepo extends JpaRepository<ReportDef, String> {
        List<ReportDef> findAllByOrderBySortAsc();
    }

    public interface RoleReportRepo extends JpaRepository<RoleReport, RoleReport.Key> {
        List<RoleReport> findByRoleId(Long roleId);
    }
}
