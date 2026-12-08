package vn.siam.bidding.audit;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface AuditLogRepo extends JpaRepository<AuditLog, Long> {
    @Query("""
        select a from AuditLog a
        where (:kind is null or a.kind = :kind)
          and (:q is null or lower(a.action) like :q or lower(coalesce(a.target,'')) like :q
               or lower(coalesce(a.username,'')) like :q or lower(coalesce(a.detail,'')) like :q)
        order by a.at desc""")
    Page<AuditLog> search(String kind, String q, Pageable p);
}
