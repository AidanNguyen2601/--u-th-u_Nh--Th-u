package vn.siam.bidding.report;

import com.lowagie.text.Document;
import com.lowagie.text.DocumentException;
import com.lowagie.text.Element;
import com.lowagie.text.PageSize;
import com.lowagie.text.Paragraph;
import com.lowagie.text.Phrase;
import com.lowagie.text.pdf.BaseFont;
import com.lowagie.text.pdf.PdfPCell;
import com.lowagie.text.pdf.PdfPTable;
import com.lowagie.text.pdf.PdfWriter;
import org.apache.poi.ss.usermodel.*;
import org.apache.poi.ss.util.CellRangeAddress;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import vn.siam.bidding.common.ApiException;
import vn.siam.bidding.report.ReportResult.Col;
import vn.siam.bidding.report.ReportResult.Kpi;
import vn.siam.bidding.report.ReportResult.Section;

import java.awt.Color;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.IOException;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.text.DecimalFormat;
import java.text.DecimalFormatSymbols;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.format.DateTimeFormatter;
import java.time.temporal.TemporalAccessor;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/** Xuat bao cao ra Excel (.xlsx), PDF va CSV. Them dinh dang moi: them 1 nhanh trong export(). */
@Component
public class ReportExporter {
    private static final Logger log = LoggerFactory.getLogger(ReportExporter.class);
    private static final DateTimeFormatter DMY = DateTimeFormatter.ofPattern("dd/MM/yyyy");
    private static final DateTimeFormatter DMYHM = DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm");
    private final String fontPath;

    public ReportExporter(@Value("${app.pdf.font:}") String fontPath) { this.fontPath = fontPath; }

    public record Output(byte[] bytes, String contentType, String extension) {}

    public Output export(ReportResult r, String format) {
        try {
            return switch (format.toLowerCase(Locale.ROOT)) {
                case "xlsx", "excel" -> new Output(xlsx(r), "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", "xlsx");
                case "pdf" -> new Output(pdf(r), "application/pdf", "pdf");
                case "csv" -> new Output(csv(r), "text/csv; charset=UTF-8", "csv");
                default -> throw ApiException.bad("Định dạng xuất không hỗ trợ: " + format + " (dùng xlsx, pdf, csv)");
            };
        } catch (IOException | DocumentException e) {
            throw new IllegalStateException("Lỗi xuất báo cáo", e);
        }
    }

    // ------------------------------------------------------------------ dinh dang gia tri
    static String text(Object v, String type) {
        if (v == null) return "";
        if (v instanceof LocalDate d) return d.format(DMY);
        if (v instanceof OffsetDateTime d) return d.format(DMYHM);
        if (v instanceof TemporalAccessor) return v.toString();
        if (v instanceof Number n) {
            DecimalFormatSymbols sy = new DecimalFormatSymbols(new Locale("vi", "VN"));
            return switch (type) {
                case "pct" -> new DecimalFormat("#,##0.0", sy).format(n.doubleValue()) + "%";
                case "money", "num" -> new DecimalFormat(n instanceof BigDecimal bd && bd.scale() > 0 && "num".equals(type) ? "#,##0.##" : "#,##0", sy).format(n);
                default -> n.toString();
            };
        }
        if (v instanceof Boolean b) return b ? "Có" : "Không";
        return String.valueOf(v);
    }

    private static String header(ReportResult r) {
        return r.title() + (r.subtitle() == null ? "" : " · " + r.subtitle());
    }

    private static String footer(ReportResult r) {
        return "Lập lúc " + r.generatedAt().format(DMYHM) + " bởi " + r.generatedBy() + " · Siam Brothers · Hệ thống quản lý đấu thầu";
    }

    // ------------------------------------------------------------------ CSV
    private byte[] csv(ReportResult r) {
        StringBuilder sb = new StringBuilder("\uFEFF");   // BOM de Excel mo dung tieng Viet
        line(sb, List.of(header(r)));
        line(sb, List.of(footer(r)));
        if (!r.kpis().isEmpty()) {
            sb.append('\n');
            for (Kpi k : r.kpis()) line(sb, List.of(k.label(), text(k.value(), k.type())));
        }
        for (Section s : r.sections()) {
            sb.append('\n');
            if (s.title() != null) line(sb, List.of(s.title()));
            line(sb, s.cols().stream().map(Col::label).toList());
            for (Map<String, Object> row : s.rows()) line(sb, s.cols().stream().map(c -> plain(row.get(c.key()))).toList());
            if (s.totals() != null && !s.totals().isEmpty())
                line(sb, s.cols().stream().map(c -> s.totals().containsKey(c.key()) ? plain(s.totals().get(c.key())) : c == s.cols().get(0) ? "Tổng" : "").toList());
        }
        for (String n : r.notes()) { sb.append('\n'); line(sb, List.of(n)); }
        return sb.toString().getBytes(StandardCharsets.UTF_8);
    }

    /** CSV giu so tho de de tinh tiep */
    private static String plain(Object v) {
        if (v == null) return "";
        if (v instanceof BigDecimal b) return b.toPlainString();
        if (v instanceof Number) return v.toString();
        return text(v, "text");
    }

    private static void line(StringBuilder sb, List<String> cells) {
        for (int i = 0; i < cells.size(); i++) {
            if (i > 0) sb.append(',');
            String c = cells.get(i) == null ? "" : cells.get(i);
            sb.append(c.contains(",") || c.contains("\"") || c.contains("\n") ? "\"" + c.replace("\"", "\"\"") + "\"" : c);
        }
        sb.append('\n');
    }

    // ------------------------------------------------------------------ Excel
    private byte[] xlsx(ReportResult r) throws IOException {
        try (Workbook wb = new XSSFWorkbook(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            Sheet sh = wb.createSheet("Bao cao");
            DataFormat df = wb.createDataFormat();
            Font bold = wb.createFont();
            bold.setBold(true);
            Font titleF = wb.createFont();
            titleF.setBold(true);
            titleF.setFontHeightInPoints((short) 14);
            Font white = wb.createFont();
            white.setBold(true);
            white.setColor(IndexedColors.WHITE.getIndex());

            CellStyle title = wb.createCellStyle();
            title.setFont(titleF);
            CellStyle sec = wb.createCellStyle();
            sec.setFont(bold);
            CellStyle head = wb.createCellStyle();
            head.setFont(white);
            head.setFillForegroundColor(IndexedColors.ROYAL_BLUE.getIndex());
            head.setFillPattern(FillPatternType.SOLID_FOREGROUND);
            head.setWrapText(true);
            head.setVerticalAlignment(VerticalAlignment.CENTER);
            CellStyle money = wb.createCellStyle();
            money.setDataFormat(df.getFormat("#,##0"));
            CellStyle num = wb.createCellStyle();
            num.setDataFormat(df.getFormat("#,##0.##"));
            CellStyle pct = wb.createCellStyle();
            pct.setDataFormat(df.getFormat("0.0\"%\""));
            CellStyle date = wb.createCellStyle();
            date.setDataFormat(df.getFormat("dd/mm/yyyy"));
            CellStyle totalS = wb.createCellStyle();
            totalS.setFont(bold);
            totalS.setDataFormat(df.getFormat("#,##0"));
            totalS.setBorderTop(BorderStyle.THIN);

            int rn = 0;
            Row row = sh.createRow(rn++);
            cell(row, 0, r.title(), title);
            row = sh.createRow(rn++);
            cell(row, 0, (r.subtitle() == null ? "" : r.subtitle() + " · ") + footer(r), null);
            int maxCols = r.sections().stream().mapToInt(s -> s.cols().size()).max().orElse(2);
            if (!r.kpis().isEmpty()) {
                rn++;
                for (Kpi k : r.kpis()) {
                    row = sh.createRow(rn++);
                    cell(row, 0, k.label(), sec);
                    write(row.createCell(1), k.value(), k.type(), money, num, pct, date);
                    if (k.hint() != null) cell(row, 2, k.hint(), null);
                }
            }
            for (Section s : r.sections()) {
                rn++;
                if (s.title() != null) {
                    row = sh.createRow(rn++);
                    cell(row, 0, s.title(), sec);
                }
                row = sh.createRow(rn++);
                row.setHeightInPoints(30);
                for (int i = 0; i < s.cols().size(); i++) cell(row, i, s.cols().get(i).label(), head);
                int firstData = rn;
                for (Map<String, Object> d : s.rows()) {
                    row = sh.createRow(rn++);
                    for (int i = 0; i < s.cols().size(); i++) {
                        Col c = s.cols().get(i);
                        write(row.createCell(i), d.get(c.key()), c.type(), money, num, pct, date);
                    }
                }
                if (s.totals() != null && !s.totals().isEmpty()) {
                    row = sh.createRow(rn++);
                    for (int i = 0; i < s.cols().size(); i++) {
                        Col c = s.cols().get(i);
                        Object v = s.totals().get(c.key());
                        Cell cl = row.createCell(i);
                        if (i == 0 && v == null) cl.setCellValue("Tổng");
                        else write(cl, v, c.type(), money, num, pct, date);
                        cl.setCellStyle(totalS);
                    }
                }
                if (s.rows().size() > 0 && rn - firstData > 1) sh.setAutoFilter(new CellRangeAddress(firstData - 1, firstData - 1, 0, s.cols().size() - 1));
            }
            for (String n : r.notes()) {
                row = sh.createRow(++rn);
                cell(row, 0, n, null);
                rn++;
            }
            for (int i = 0; i < Math.max(maxCols, 3); i++) {
                sh.autoSizeColumn(i);
                sh.setColumnWidth(i, Math.min(Math.max(sh.getColumnWidth(i), 3000), 14000));
            }
            sh.createFreezePane(0, 2);
            wb.write(out);
            return out.toByteArray();
        }
    }

    private static void cell(Row row, int i, String v, CellStyle st) {
        Cell c = row.createCell(i);
        c.setCellValue(v);
        if (st != null) c.setCellStyle(st);
    }

    private static void write(Cell c, Object v, String type, CellStyle money, CellStyle num, CellStyle pct, CellStyle date) {
        if (v == null) return;
        if (v instanceof Number n) {
            c.setCellValue(n.doubleValue());
            c.setCellStyle("money".equals(type) ? money : "pct".equals(type) ? pct : num);
        } else if (v instanceof LocalDate d) {
            c.setCellValue(d);
            c.setCellStyle(date);
        } else {
            c.setCellValue(text(v, type));
        }
    }

    // ------------------------------------------------------------------ PDF
    private BaseFont baseFont() throws IOException, DocumentException {
        List<String> candidates = new java.util.ArrayList<>();
        if (fontPath != null && !fontPath.isBlank()) candidates.add(fontPath);
        candidates.addAll(List.of("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "/usr/share/fonts/dejavu/DejaVuSans.ttf",
                "/usr/share/fonts/TTF/DejaVuSans.ttf", "C:/Windows/Fonts/arial.ttf", "C:/Windows/Fonts/segoeui.ttf",
                "/System/Library/Fonts/Supplemental/Arial.ttf"));
        for (String p : candidates) if (new File(p).exists()) return BaseFont.createFont(p, BaseFont.IDENTITY_H, BaseFont.EMBEDDED);
        log.warn("Khong tim thay phong chu Unicode cho PDF, tieng Viet co the hien thi sai. Dat app.pdf.font");
        return BaseFont.createFont(BaseFont.HELVETICA, BaseFont.CP1252, BaseFont.NOT_EMBEDDED);
    }

    private byte[] pdf(ReportResult r) throws IOException, DocumentException {
        BaseFont bf = baseFont();
        com.lowagie.text.Font fTitle = new com.lowagie.text.Font(bf, 15, com.lowagie.text.Font.BOLD, new Color(0x0F, 0x25, 0x40));
        com.lowagie.text.Font fSec = new com.lowagie.text.Font(bf, 11, com.lowagie.text.Font.BOLD, new Color(0x2A, 0x6D, 0xB4));
        com.lowagie.text.Font fHead = new com.lowagie.text.Font(bf, 8, com.lowagie.text.Font.BOLD, Color.WHITE);
        com.lowagie.text.Font fCell = new com.lowagie.text.Font(bf, 8);
        com.lowagie.text.Font fBold = new com.lowagie.text.Font(bf, 8, com.lowagie.text.Font.BOLD);
        com.lowagie.text.Font fSmall = new com.lowagie.text.Font(bf, 8, com.lowagie.text.Font.NORMAL, Color.GRAY);
        com.lowagie.text.Font fKpiV = new com.lowagie.text.Font(bf, 13, com.lowagie.text.Font.BOLD, new Color(0x0F, 0x25, 0x40));

        ByteArrayOutputStream out = new ByteArrayOutputStream();
        Document doc = new Document(PageSize.A4.rotate(), 28, 28, 28, 28);
        PdfWriter.getInstance(doc, out);
        doc.open();
        doc.add(new Paragraph(r.title(), fTitle));
        doc.add(new Paragraph((r.subtitle() == null ? "" : r.subtitle() + " · ") + footer(r), fSmall));
        if (!r.kpis().isEmpty()) {
            PdfPTable kt = new PdfPTable(Math.min(r.kpis().size(), 6));
            kt.setWidthPercentage(100);
            kt.setSpacingBefore(10);
            for (Kpi k : r.kpis()) {
                PdfPCell c = new PdfPCell();
                c.setBorderColor(new Color(0xE4, 0xE9, 0xEF));
                c.setPadding(6);
                c.addElement(new Paragraph(k.label(), fSmall));
                c.addElement(new Paragraph(text(k.value(), k.type()), fKpiV));
                if (k.hint() != null) c.addElement(new Paragraph(k.hint(), fSmall));
                kt.addCell(c);
            }
            int rest = r.kpis().size() % Math.min(r.kpis().size(), 6);
            if (rest != 0) for (int i = rest; i < Math.min(r.kpis().size(), 6); i++) { PdfPCell e = new PdfPCell(); e.setBorder(0); kt.addCell(e); }
            doc.add(kt);
        }
        for (Section s : r.sections()) {
            if (s.title() != null) {
                Paragraph p = new Paragraph(s.title(), fSec);
                p.setSpacingBefore(12);
                p.setSpacingAfter(4);
                doc.add(p);
            }
            PdfPTable t = new PdfPTable(s.cols().size());
            t.setWidthPercentage(100);
            t.setHeaderRows(1);
            for (Col c : s.cols()) {
                PdfPCell h = new PdfPCell(new Phrase(c.label(), fHead));
                h.setBackgroundColor(new Color(0x2A, 0x6D, 0xB4));
                h.setPadding(4);
                t.addCell(h);
            }
            boolean alt = false;
            for (Map<String, Object> d : s.rows()) {
                for (Col c : s.cols()) {
                    PdfPCell cl = new PdfPCell(new Phrase(text(d.get(c.key()), c.type()), fCell));
                    cl.setPadding(3);
                    if (isNum(c.type())) cl.setHorizontalAlignment(Element.ALIGN_RIGHT);
                    if (alt) cl.setBackgroundColor(new Color(0xF5, 0xF7, 0xFA));
                    cl.setBorderColor(new Color(0xE4, 0xE9, 0xEF));
                    t.addCell(cl);
                }
                alt = !alt;
            }
            if (s.rows().isEmpty()) {
                PdfPCell e = new PdfPCell(new Phrase("Không có dữ liệu", fSmall));
                e.setColspan(s.cols().size());
                e.setPadding(4);
                t.addCell(e);
            }
            if (s.totals() != null && !s.totals().isEmpty()) {
                for (int i = 0; i < s.cols().size(); i++) {
                    Col c = s.cols().get(i);
                    Object v = s.totals().get(c.key());
                    PdfPCell cl = new PdfPCell(new Phrase(i == 0 && v == null ? "Tổng" : text(v, c.type()), fBold));
                    cl.setPadding(3);
                    if (isNum(c.type())) cl.setHorizontalAlignment(Element.ALIGN_RIGHT);
                    t.addCell(cl);
                }
            }
            doc.add(t);
        }
        for (String n : r.notes()) {
            Paragraph p = new Paragraph(n, fSmall);
            p.setSpacingBefore(6);
            doc.add(p);
        }
        doc.close();
        return out.toByteArray();
    }

    private static boolean isNum(String t) { return "num".equals(t) || "money".equals(t) || "pct".equals(t); }
}
