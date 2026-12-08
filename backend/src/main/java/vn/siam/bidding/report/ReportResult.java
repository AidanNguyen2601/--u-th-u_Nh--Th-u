package vn.siam.bidding.report;

import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/** Ket qua bao cao dung chung cho man hinh va cac dinh dang xuat (Excel, PDF, CSV). */
public record ReportResult(String code, String title, String subtitle, OffsetDateTime generatedAt, String generatedBy,
                           List<Kpi> kpis, List<Section> sections, List<String> notes, Map<String, Object> params) {

    /** type: text | num | money | pct | date */
    public record Col(String key, String label, String type) {}

    public record Kpi(String label, Object value, String type, String hint) {}

    public record Section(String title, List<Col> cols, List<Map<String, Object>> rows, Map<String, Object> totals) {}

    public static Builder builder(String code, String title) { return new Builder(code, title); }

    public static final class Builder {
        private final String code, title;
        private String subtitle;
        private final List<Kpi> kpis = new ArrayList<>();
        private final List<Section> sections = new ArrayList<>();
        private final List<String> notes = new ArrayList<>();
        private Map<String, Object> params = Map.of();

        Builder(String code, String title) {
            this.code = code;
            this.title = title;
        }

        public Builder subtitle(String s) { subtitle = s; return this; }
        public Builder kpi(String label, Object value, String type, String hint) { kpis.add(new Kpi(label, value, type, hint)); return this; }
        public Builder section(String title, List<Col> cols, List<Map<String, Object>> rows, Map<String, Object> totals) {
            sections.add(new Section(title, cols, rows, totals));
            return this;
        }
        public Builder note(String n) { notes.add(n); return this; }
        public Builder params(Map<String, Object> p) { params = p; return this; }

        public ReportResult build(String by) {
            return new ReportResult(code, title, subtitle, OffsetDateTime.now(), by, kpis, sections, notes, params);
        }
    }
}
