package vn.siam.bidding.common;

import java.math.BigDecimal;
import java.util.LinkedHashMap;
import java.util.Map;

/** Tien ich dung Map cho phan hoi JSON va doc body linh hoat. */
public final class Maps {
    private Maps() {}

    /** of("k1", v1, "k2", v2...) giu thu tu, cho phep gia tri null. */
    public static Map<String, Object> of(Object... kv) {
        Map<String, Object> m = new LinkedHashMap<>();
        for (int i = 0; i + 1 < kv.length; i += 2) m.put(String.valueOf(kv[i]), kv[i + 1]);
        return m;
    }

    public static String str(Map<String, Object> m, String k) {
        Object v = m == null ? null : m.get(k);
        return v == null ? null : String.valueOf(v).trim();
    }

    public static Long lng(Map<String, Object> m, String k) {
        Object v = m == null ? null : m.get(k);
        if (v == null || String.valueOf(v).isBlank()) return null;
        if (v instanceof Number n) return n.longValue();
        return Long.parseLong(String.valueOf(v).trim());
    }

    public static BigDecimal dec(Object v) {
        if (v == null || String.valueOf(v).isBlank()) return null;
        if (v instanceof BigDecimal b) return b;
        if (v instanceof Number n) return new BigDecimal(n.toString());
        return new BigDecimal(String.valueOf(v).replace(",", "").trim());
    }

    public static boolean bool(Map<String, Object> m, String k) {
        Object v = m == null ? null : m.get(k);
        if (v instanceof Boolean b) return b;
        return v != null && Boolean.parseBoolean(String.valueOf(v));
    }
}
