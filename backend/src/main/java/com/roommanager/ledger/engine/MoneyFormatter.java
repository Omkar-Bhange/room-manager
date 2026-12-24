package com.roommanager.ledger.engine;

import java.util.Locale;

public final class MoneyFormatter {

    private MoneyFormatter() {
    }

    /**
     * Formats signed integer paise into INR string, e.g. 150000 -> "₹1500.00", -50000 -> "-₹500.00".
     */
    public static String formatInr(long paise) {
        boolean negative = paise < 0;
        long abs = Math.abs(paise);
        long rupees = abs / 100;
        long rem = abs % 100;
        String sign = negative ? "-" : "";
        return String.format(Locale.ROOT, "%s₹%d.%02d", sign, rupees, rem);
    }
}
