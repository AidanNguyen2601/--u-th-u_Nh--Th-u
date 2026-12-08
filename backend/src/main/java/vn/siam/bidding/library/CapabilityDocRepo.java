package vn.siam.bidding.library;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface CapabilityDocRepo extends JpaRepository<CapabilityDoc, Long> {
    List<CapabilityDoc> findAllByOrderByCategoryAscCodeAsc();
    boolean existsByCode(String code);
}
