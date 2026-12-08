package vn.siam.bidding.pr;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;

import java.util.Collection;
import java.util.List;

public final class PrRepos {
    private PrRepos() {}

    public interface PrRepo extends JpaRepository<PurchaseRequest, Long> {
        List<PurchaseRequest> findAllByOrderByCreatedAtDesc();
        List<PurchaseRequest> findByBidId(Long bidId);
        long countByBidId(Long bidId);
    }

    public interface PrLineRepo extends JpaRepository<PrLine, Long> {
        List<PrLine> findByPrIdOrderByLineNoAsc(Long prId);
        List<PrLine> findByPrIdIn(Collection<Long> ids);
        @Modifying @Query("delete from PrLine l where l.prId = ?1")
        void deleteByPr(Long prId);
    }
}
