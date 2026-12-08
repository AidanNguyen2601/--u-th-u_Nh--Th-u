package vn.siam.bidding.bid;

import vn.siam.bidding.common.Maps;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.*;

/** Tinh hieu qua kinh doanh (P&L noi bo) cua goi: chi phi 8 nhom A-H, loi nhuan, bien %, gia san, muc so nguong. */
public final class HqCalc {
    private HqCalc() {}

    public record Result(BigDecimal price, BigDecimal totalCost, BigDecimal profit, BigDecimal margin, BigDecimal floor,
                         String level, String levelLabel, Map<String, BigDecimal> byGroup) {
        public Map<String, Object> toMap() {
            return Maps.of("price", price, "totalCost", totalCost, "profit", profit, "margin", margin, "floor", floor,
                    "level", level, "levelLabel", levelLabel, "byGroup", byGroup);
        }
    }

    public static BigDecimal amount(Map<String, Object> row) {
        BigDecimal q = Optional.ofNullable(Maps.dec(row.get("qty"))).orElse(BigDecimal.ZERO);
        BigDecimal p = Optional.ofNullable(Maps.dec(row.get("unitPrice"))).orElse(BigDecimal.ZERO);
        return q.multiply(p).setScale(0, RoundingMode.HALF_UP);
    }

    public static Result calc(BigDecimal price, List<Map<String, Object>> rows, BigDecimal minPct, BigDecimal bufPct) {
        Map<String, BigDecimal> byGroup = new TreeMap<>();
        BigDecimal total = BigDecimal.ZERO;
        for (Map<String, Object> r : rows == null ? List.<Map<String, Object>>of() : rows) {
            BigDecimal a = amount(r);
            total = total.add(a);
            byGroup.merge(String.valueOf(r.getOrDefault("group", "?")), a, BigDecimal::add);
        }
        BigDecimal p = price == null ? BigDecimal.ZERO : price;
        BigDecimal profit = p.subtract(total);
        BigDecimal margin = p.signum() == 0 ? BigDecimal.ZERO : profit.multiply(BigDecimal.valueOf(100)).divide(p, 1, RoundingMode.HALF_UP);
        BigDecimal one = BigDecimal.ONE.subtract(minPct.divide(BigDecimal.valueOf(100), 6, RoundingMode.HALF_UP));
        BigDecimal floor = one.signum() <= 0 ? null : total.divide(one, 0, RoundingMode.UP);
        String level, label;
        if (margin.compareTo(minPct.add(bufPct)) >= 0) { level = "DAT"; label = "Đạt"; }
        else if (margin.compareTo(minPct) >= 0) { level = "SAT"; label = "Sát ngưỡng"; }
        else { level = "DUOI"; label = "Dưới ngưỡng"; }
        return new Result(p, total, profit, margin, floor, level, label, byGroup);
    }

    /** Gan thanh tien cho tung dong de tra ve app */
    public static List<Map<String, Object>> withAmounts(List<Map<String, Object>> rows) {
        List<Map<String, Object>> out = new ArrayList<>();
        if (rows == null) return out;
        for (Map<String, Object> r : rows) {
            Map<String, Object> m = new LinkedHashMap<>(r);
            m.put("amount", amount(r));
            out.add(m);
        }
        return out;
    }
}
