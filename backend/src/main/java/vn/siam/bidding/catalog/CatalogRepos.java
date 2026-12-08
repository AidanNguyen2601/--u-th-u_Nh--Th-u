package vn.siam.bidding.catalog;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public final class CatalogRepos {
    private CatalogRepos() {}

    public interface CatalogItemRepo extends JpaRepository<CatalogItem, Long> {
        List<CatalogItem> findByTypeOrderBySortAsc(String type);
        Optional<CatalogItem> findByTypeAndCode(String type, String code);
    }

    public interface AppSettingRepo extends JpaRepository<AppSetting, String> {}

    public interface ApprovalRuleRepo extends JpaRepository<ApprovalRule, Long> {
        List<ApprovalRule> findAllByOrderBySortAsc();
    }

    public interface PlanTemplateRepo extends JpaRepository<PlanTemplate, String> {
        List<PlanTemplate> findByActiveTrueOrderBySortAsc();
        List<PlanTemplate> findAllByOrderBySortAsc();
    }
}
