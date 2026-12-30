package com.roommanager.ledger.model;

/**
 * Independent member ledger wallet/account buckets.
 * Every payment, refund, opening balance, expense split, and transfer strictly
 * belongs to one bucket so advance rent never auto-settles cooking or electricity.
 */
public enum AccountBucket {
    RENT("Room Rent"),
    COOKING("Cooking"),
    ELECTRICITY("Electricity"),
    PARCEL("Daily Parcel"),
    GENERAL("General");

    private final String label;

    AccountBucket(String label) {
        this.label = label;
    }

    public String label() {
        return label;
    }

    public static AccountBucket fromExpense(ExpenseCategory category) {
        if (category == null) {
            return GENERAL;
        }
        return switch (category) {
            case RENT -> RENT;
            case COOKING -> COOKING;
            case ELECTRICITY -> ELECTRICITY;
            case PARCEL -> PARCEL;
            case OTHER -> GENERAL;
        };
    }

    public static AccountBucket fromOpening(OpeningBalanceCategory category) {
        if (category == null) {
            return GENERAL;
        }
        return switch (category) {
            case RENT -> RENT;
            case COOKING -> COOKING;
            case ELECTRICITY -> ELECTRICITY;
            case PARCEL -> PARCEL;
            case GENERAL -> GENERAL;
        };
    }

    public static AccountBucket fromPayment(PaymentBucket bucket) {
        if (bucket == null) {
            return GENERAL;
        }
        return switch (bucket) {
            case RENT -> RENT;
            case COOKING -> COOKING;
            case ELECTRICITY -> ELECTRICITY;
            case PARCEL -> PARCEL;
            case GENERAL, ADVANCE -> GENERAL;
        };
    }
}
