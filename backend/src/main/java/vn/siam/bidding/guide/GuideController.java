package vn.siam.bidding.guide;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import vn.siam.bidding.bid.Bid;
import vn.siam.bidding.bid.BidRepos.BidRepo;
import vn.siam.bidding.bid.BidRepos.BidUnitCardRepo;
import vn.siam.bidding.bid.BidUnitCard;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.pr.PrRepos.PrRepo;
import vn.siam.bidding.pr.PurchaseRequest;
import vn.siam.bidding.security.AccessService;
import vn.siam.bidding.security.AccessService.Ctx;
import vn.siam.bidding.security.AuthUser;
import vn.siam.bidding.security.CurrentUser;

import java.time.LocalDate;
import java.util.*;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * Kich ban nghiep vu: voi moi buoc cua quy trinh, tra ve cac goi (PR) dang dung dung buoc do
 * de nguoi dung bam vao mo thu. Chi tra goi trong vung du lieu cua nguoi xem.
 */
@RestController
@RequestMapping("/api/guide")
public class GuideController {
    private static final int LIMIT = 4;
    private final BidRepo bids;
    private final BidUnitCardRepo cards;
    private final PrRepo prs;
    private final AccessService access;

    public GuideController(BidRepo bids, BidUnitCardRepo cards, PrRepo prs, AccessService access) {
        this.bids = bids;
        this.cards = cards;
        this.prs = prs;
        this.access = access;
    }

    /**
     * Khoa tra ve:
     *  - trang thai con cua goi (g1-moi, g2, g3-hq, g4-c3, g5-ky, truot-cho, dong ...)
     *  - plan-pending: goi cho Truong ban xac nhan phan cong
     *  - card-{rd|nm|vt}-{CHUA|DANG|CHO|CHOT}: the boc tach GĐT2
     *  - stage-late: goi qua han giai doan
     *  - pr-{trang thai}: PR mua hang
     */
    @GetMapping("/samples")
    public Map<String, Object> samples() {
        AuthUser u = CurrentUser.get();
        Ctx ac = access.ctx(u);
        // goi mau (GT-nam-001..027) len truoc, roi den goi sinh them
        Comparator<Bid> order = Comparator.comparing((Bid b) -> isBulk(b) ? 1 : 0).thenComparing(Bid::getCode);
        List<Bid> visible = bids.findAll().stream().filter(ac::sees).sorted(order).toList();
        Function<Bid, Map<String, Object>> dto = b -> Maps.of("code", b.getCode(), "name", b.getName());

        Map<String, List<Map<String, Object>>> out = new LinkedHashMap<>();
        for (Bid b : visible) add(out, b.getSubStatus(), dto.apply(b));
        visible.stream().filter(b -> "DANG".equals(b.getStatus()) && !b.isPlanConfirmed()).forEach(b -> add(out, "plan-pending", dto.apply(b)));
        visible.stream().filter(b -> "DANG".equals(b.getStatus()) && b.getStageDue() != null && b.getStageDue().isBefore(LocalDate.now()))
                .forEach(b -> add(out, "stage-late", dto.apply(b)));

        Map<Long, Bid> active = visible.stream().filter(b -> "DANG".equals(b.getStatus()) && b.getStage() == 2)
                .collect(Collectors.toMap(Bid::getId, b -> b, (a, b) -> a, LinkedHashMap::new));
        if (!active.isEmpty()) {
            List<BidUnitCard> cs = cards.findByBidIdIn(active.keySet());
            for (Bid b : active.values()) {
                cs.stream().filter(c -> c.getBidId().equals(b.getId()))
                        .forEach(c -> add(out, "card-" + c.getUnit() + "-" + c.getStatus(), dto.apply(b)));
            }
        }

        Map<Long, Bid> byId = visible.stream().collect(Collectors.toMap(Bid::getId, b -> b));
        List<PurchaseRequest> list = prs.findAllByOrderByCreatedAtDesc().stream()
                .filter(p -> p.getBidId() == null || byId.containsKey(p.getBidId())).toList();
        for (PurchaseRequest p : list) {
            Bid b = p.getBidId() == null ? null : byId.get(p.getBidId());
            add(out, "pr-" + p.getStatus(), Maps.of("code", p.getCode(), "name", p.getName(), "bidCode", b == null ? null : b.getCode()));
        }
        return Maps.of("samples", out, "bidCount", visible.size());
    }

    private static void add(Map<String, List<Map<String, Object>>> out, String key, Map<String, Object> v) {
        if (key == null) return;
        List<Map<String, Object>> l = out.computeIfAbsent(key, k -> new ArrayList<>());
        if (l.size() < LIMIT) l.add(v);
    }

    private static boolean isBulk(Bid b) {
        String[] p = b.getCode().split("-");
        try {
            return Integer.parseInt(p[1]) < LocalDate.now().getYear() || Integer.parseInt(p[2]) >= 101;
        } catch (RuntimeException e) {
            return true;
        }
    }
}
