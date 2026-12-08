package vn.siam.bidding.report;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import vn.siam.bidding.security.AccessService;
import vn.siam.bidding.security.AccessService.Level;
import vn.siam.bidding.security.AuthUser;
import vn.siam.bidding.security.CurrentUser;

import java.util.Map;

/** Man Tong quan (dashboard): chi so, bieu do theo vung du lieu cua nguoi xem; so lieu tien theo quyen khu Gia */
@RestController
@RequestMapping("/api/dashboard")
public class DashboardController {
    private final ReportService svc;
    private final AccessService access;

    public DashboardController(ReportService svc, AccessService access) {
        this.svc = svc;
        this.access = access;
    }

    @GetMapping
    public Map<String, Object> get() {
        AuthUser u = CurrentUser.get();
        access.require(u, "p-bids", Level.VIEW);
        return svc.dashboard(u);
    }
}
