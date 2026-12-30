package com.roommanager.ledger.model;

import java.time.Instant;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.Locale;
import java.util.regex.Pattern;

public final class BillingMonthUtil {

    private static final Pattern YYYY_MM = Pattern.compile("^\\d{4}-(0[1-9]|1[0-2])$");
    private static final DateTimeFormatter LABEL_FMT = DateTimeFormatter.ofPattern("MMM yyyy", Locale.ENGLISH);

    private BillingMonthUtil() {
    }

    public static String fromDate(LocalDate date) {
        LocalDate d = date != null ? date : LocalDate.now();
        return YearMonth.from(d).toString();
    }

    public static String fromInstant(Instant instant) {
        Instant t = instant != null ? instant : Instant.now();
        return YearMonth.from(t.atZone(ZoneOffset.UTC).toLocalDate()).toString();
    }

    public static String fromPeriodLabelOrDate(String periodLabel, LocalDate fallbackDate) {
        if (periodLabel != null) {
            String trimmed = periodLabel.trim();
            if (YYYY_MM.matcher(trimmed).matches()) {
                return trimmed;
            }
            if (trimmed.length() >= 7 && YYYY_MM.matcher(trimmed.substring(0, 7)).matches()) {
                return trimmed.substring(0, 7);
            }
        }
        return fromDate(fallbackDate);
    }

    public static String normalizeOrDefault(String raw, String defaultMonth) {
        if (raw == null || raw.isBlank()) {
            return defaultMonth;
        }
        String trimmed = raw.trim();
        if (!YYYY_MM.matcher(trimmed).matches()) {
            throw new IllegalArgumentException("Billing month must be in YYYY-MM format (e.g. 2027-01)");
        }
        return trimmed;
    }

    public static boolean isFutureMonth(String billingMonth) {
        if (billingMonth == null || !YYYY_MM.matcher(billingMonth).matches()) {
            return false;
        }
        return YearMonth.parse(billingMonth).isAfter(YearMonth.now());
    }

    public static String displayLabel(String billingMonth) {
        if (billingMonth == null || !YYYY_MM.matcher(billingMonth).matches()) {
            return billingMonth == null ? "" : billingMonth;
        }
        return YearMonth.parse(billingMonth).format(LABEL_FMT);
    }
}
