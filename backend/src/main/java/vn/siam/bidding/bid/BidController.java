package vn.siam.bidding.bid;

import org.springframework.core.io.Resource;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.security.AccessService;
import vn.siam.bidding.security.AccessService.Level;
import vn.siam.bidding.security.CurrentUser;
import vn.siam.bidding.task.PlanService;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/bids")
public class BidController {
    private final BidService svc;
    private final BidWorkflow wf;
    private final PlanService plan;
    private final AccessService access;

    public BidController(BidService svc, BidWorkflow wf, PlanService plan, AccessService access) {
        this.svc = svc;
        this.wf = wf;
        this.plan = plan;
        this.access = access;
    }

    /** Loc: q, stage, status (DANG|TRUNG|TRUOT|DONG), flag (late|soon|ok), region, investor, mine=true, active=true */
    @GetMapping
    public List<Map<String, Object>> list(@RequestParam Map<String, String> f) { return svc.list(CurrentUser.get(), f); }

    @GetMapping("/pipeline")
    public List<Map<String, Object>> pipeline() { return svc.pipeline(CurrentUser.get()); }

    /** Buoc 2 khi tao goi: viec sinh san theo SLA */
    @GetMapping("/plan-preview")
    public List<Map<String, Object>> planPreview(@RequestParam String deadline, @RequestParam(required = false) Long ownerId) {
        var u = CurrentUser.get();
        access.require(u, "p-bids", Level.EDIT);
        return plan.preview(LocalDate.parse(deadline), ownerId == null ? u.id() : ownerId, u.departmentId());
    }

    @PostMapping
    public Map<String, Object> create(@RequestBody Map<String, Object> b) { return svc.create(CurrentUser.get(), b); }

    @GetMapping("/{id}")
    public Map<String, Object> detail(@PathVariable String id) { return svc.detail(CurrentUser.get(), id); }

    @PutMapping("/{id}")
    public Map<String, Object> update(@PathVariable String id, @RequestBody Map<String, Object> b) { return svc.update(CurrentUser.get(), id, b); }

    /** Thuc hien thao tac nghiep vu. body tuy thao tac: unit, step, note, result, answers, participate, win ... */
    @PostMapping("/{id}/actions/{action}")
    public Map<String, Object> action(@PathVariable String id, @PathVariable String action, @RequestBody(required = false) Map<String, Object> b) {
        return wf.execute(CurrentUser.get(), id, action, b == null ? Map.of() : b);
    }

    @PutMapping("/{id}/price")
    public Map<String, Object> price(@PathVariable String id, @RequestBody Map<String, Object> b) { return svc.savePrice(CurrentUser.get(), id, b); }

    @PutMapping("/{id}/cost")
    public Map<String, Object> cost(@PathVariable String id, @RequestBody Map<String, Object> b) { return svc.saveCost(CurrentUser.get(), id, b); }

    @PutMapping("/{id}/cards/{unit}")
    public Map<String, Object> card(@PathVariable String id, @PathVariable String unit, @RequestBody Map<String, Object> b) {
        svc.updateCard(CurrentUser.get(), id, unit, b);
        return svc.detail(CurrentUser.get(), id);
    }

    @PatchMapping("/{id}/tasks/{taskId}")
    public Map<String, Object> task(@PathVariable String id, @PathVariable Long taskId, @RequestBody Map<String, Object> b) {
        return svc.updateTask(CurrentUser.get(), id, taskId, b);
    }

    @GetMapping("/{id}/comments")
    public List<Map<String, Object>> comments(@PathVariable String id) { return svc.comments(CurrentUser.get(), id); }

    @PostMapping("/{id}/comments")
    public List<Map<String, Object>> comment(@PathVariable String id, @RequestBody Map<String, Object> b) {
        return svc.addComment(CurrentUser.get(), id, Maps.str(b, "text"));
    }

    @GetMapping("/{id}/activity")
    public List<Map<String, Object>> activity(@PathVariable String id) { return svc.activity(CurrentUser.get(), id); }

    @PostMapping(value = "/{id}/files", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public Map<String, Object> upload(@PathVariable String id, @RequestParam String area, @RequestParam MultipartFile file) throws IOException {
        return svc.upload(CurrentUser.get(), id, area, file);
    }

    @GetMapping("/{id}/files/{fileId}")
    public ResponseEntity<Resource> download(@PathVariable String id, @PathVariable Long fileId) {
        var d = svc.download(CurrentUser.get(), id, fileId);
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, ContentDisposition.attachment().filename(d.fileName(), StandardCharsets.UTF_8).build().toString())
                .contentType(d.contentType() == null ? MediaType.APPLICATION_OCTET_STREAM : MediaType.parseMediaType(d.contentType()))
                .body(d.resource());
    }
}
