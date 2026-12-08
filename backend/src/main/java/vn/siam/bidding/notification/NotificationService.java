package vn.siam.bidding.notification;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.siam.bidding.common.ApiException;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.iam.Repos.RoleRepo;
import vn.siam.bidding.iam.Repos.UserRepo;

import java.util.*;

@Service
public class NotificationService {
    private final NotificationRepo repo;
    private final UserRepo users;
    private final RoleRepo roles;

    public NotificationService(NotificationRepo repo, UserRepo users, RoleRepo roles) {
        this.repo = repo;
        this.users = users;
        this.roles = roles;
    }

    public void notify(Collection<Long> userIds, String title, String body, String link, String tone) {
        for (Long uid : new LinkedHashSet<>(userIds)) {
            if (uid == null) continue;
            Notification n = new Notification();
            n.setUserId(uid);
            n.setTitle(title);
            n.setBody(body);
            n.setLink(link);
            n.setTone(tone == null ? "info" : tone);
            repo.save(n);
        }
    }

    public void notifyUser(Long uid, String title, String body, String link, String tone) {
        if (uid != null) notify(List.of(uid), title, body, link, tone);
    }

    /** Gui toi moi nguoi dung dang hoat dong cua mot vai */
    public void notifyRole(String roleCode, String title, String body, String link, String tone) {
        roles.findByCode(roleCode).ifPresent(r ->
                notify(users.findByRoleIdAndStatus(r.getId(), "ACTIVE").stream().map(u -> u.getId()).toList(), title, body, link, tone));
    }

    public Map<String, Object> list(Long uid) {
        var items = repo.findTop100ByUserIdOrderByCreatedAtDesc(uid).stream().map(n -> Maps.of(
                "id", n.getId(), "title", n.getTitle(), "body", n.getBody(), "link", n.getLink(),
                "tone", n.getTone(), "read", n.isRead(), "createdAt", n.getCreatedAt())).toList();
        return Maps.of("unread", repo.countByUserIdAndReadFalse(uid), "items", items);
    }

    @Transactional
    public void markRead(Long uid, Long id) {
        Notification n = repo.findById(id).orElseThrow(() -> ApiException.notFound("Không tìm thấy thông báo"));
        if (!n.getUserId().equals(uid)) throw ApiException.forbidden("Không phải thông báo của bạn");
        n.setRead(true);
    }

    @Transactional
    public void markAll(Long uid) { repo.markAllRead(uid); }
}
