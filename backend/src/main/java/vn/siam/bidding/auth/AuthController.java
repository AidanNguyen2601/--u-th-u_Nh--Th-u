package vn.siam.bidding.auth;

import org.springframework.web.bind.annotation.*;
import vn.siam.bidding.common.Maps;
import vn.siam.bidding.security.CurrentUser;

import java.util.Map;

@RestController
@RequestMapping("/api/auth")
public class AuthController {
    private final AuthService auth;

    public AuthController(AuthService auth) { this.auth = auth; }

    @PostMapping("/login")
    public Map<String, Object> login(@RequestBody Map<String, Object> b) {
        return auth.login(Maps.str(b, "username"), Maps.str(b, "password"));
    }

    @PostMapping("/mfa/verify")
    public Map<String, Object> mfa(@RequestBody Map<String, Object> b) {
        return auth.verifyMfa(Maps.str(b, "mfaToken"), Maps.str(b, "code"));
    }

    @GetMapping("/me")
    public Map<String, Object> me() { return auth.me(CurrentUser.get()); }

    @PostMapping("/change-password")
    public Map<String, Object> change(@RequestBody Map<String, Object> b) {
        auth.changePassword(CurrentUser.get(), Maps.str(b, "oldPassword"), Maps.str(b, "newPassword"));
        return Maps.of("ok", true);
    }

    @PostMapping("/mfa/setup")
    public Map<String, Object> mfaSetup() { return auth.mfaSetup(CurrentUser.get()); }

    @PostMapping("/mfa/enable")
    public Map<String, Object> mfaEnable(@RequestBody Map<String, Object> b) {
        auth.mfaEnable(CurrentUser.get(), Maps.str(b, "code"), true);
        return Maps.of("ok", true);
    }

    @PostMapping("/mfa/disable")
    public Map<String, Object> mfaDisable() {
        auth.mfaEnable(CurrentUser.get(), null, false);
        return Maps.of("ok", true);
    }
}
