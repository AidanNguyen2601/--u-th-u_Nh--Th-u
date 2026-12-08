package vn.siam.bidding.bid;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

public final class BidRepos {
    private BidRepos() {}

    public interface BidRepo extends JpaRepository<Bid, Long> {
        Optional<Bid> findByCode(String code);
        @Query(value = "select coalesce(max(cast(substring(code from 9) as int)), 0) from bid where code like ?1", nativeQuery = true)
        int maxSeq(String prefix);

        /** Cac goi ma nguoi dung tham gia: phu trach, duoc giao the, duoc giao viec, nguoi duyet */
        @Query(value = """
            select id from bid where owner_id = ?1
            union select bid_id from bid_unit_card where assignee_id = ?1
            union select bid_id from bid_task where assignee_id = ?1
            union select bid_id from bid_approval where approver_id = ?1
            """, nativeQuery = true)
        List<Long> participatingBidIds(Long userId);
    }

    public interface BidStageLogRepo extends JpaRepository<BidStageLog, Long> {
        List<BidStageLog> findByBidIdOrderByEnteredAtAsc(Long bidId);
        Optional<BidStageLog> findFirstByBidIdAndLeftAtIsNullOrderByEnteredAtDesc(Long bidId);
    }

    public interface BidUnitCardRepo extends JpaRepository<BidUnitCard, Long> {
        List<BidUnitCard> findByBidId(Long bidId);
        List<BidUnitCard> findByBidIdIn(Collection<Long> ids);
        Optional<BidUnitCard> findByBidIdAndUnit(Long bidId, String unit);
    }

    public interface BidPriceRepo extends JpaRepository<BidPrice, Long> {}

    public interface BidCostRepo extends JpaRepository<BidCost, Long> {}

    public interface BidApprovalRepo extends JpaRepository<BidApproval, Long> {
        List<BidApproval> findByBidIdOrderByRoundAscLevelAsc(Long bidId);
        List<BidApproval> findByBidIdInAndStatus(Collection<Long> ids, String status);
        List<BidApproval> findByStatus(String status);
        List<BidApproval> findByApproverIdAndStatusInOrderByActedAtDesc(Long approverId, Collection<String> statuses);
        @Query("select coalesce(max(a.round), 0) from BidApproval a where a.bidId = ?1")
        int maxRound(Long bidId);
    }

    public interface BidPostStepRepo extends JpaRepository<BidPostStep, Long> {
        List<BidPostStep> findByBidIdOrderByStepCodeAsc(Long bidId);
        List<BidPostStep> findByBidIdIn(Collection<Long> ids);
        Optional<BidPostStep> findByBidIdAndStepCode(Long bidId, String step);
    }

    public interface BidTaskRepo extends JpaRepository<BidTask, Long> {
        List<BidTask> findByBidIdOrderBySortAsc(Long bidId);
        List<BidTask> findByAssigneeIdAndStatusIn(Long assigneeId, Collection<String> statuses);
        List<BidTask> findByStatusIn(Collection<String> statuses);
        List<BidTask> findByBidIdAndCodeIn(Long bidId, Collection<String> codes);
        List<BidTask> findByBidIdAndRoleCode(Long bidId, String roleCode);
    }

    public interface BidCommentRepo extends JpaRepository<BidComment, Long> {
        List<BidComment> findByBidIdOrderByCreatedAtAsc(Long bidId);
    }

    public interface BidActivityRepo extends JpaRepository<BidActivity, Long> {
        List<BidActivity> findTop50ByBidIdOrderByCreatedAtDesc(Long bidId);
    }

    public interface BidFileRepo extends JpaRepository<BidFile, Long> {
        List<BidFile> findByBidIdOrderByUploadedAtDesc(Long bidId);
        List<BidFile> findByBidIdAndAreaAndFileName(Long bidId, String area, String fileName);
    }
}
