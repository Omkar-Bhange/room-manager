-- =============================================================================
-- V4: Separate Category Bucket Accounts, Billing Month Tracking, and Transfers
-- All monetary amounts remain integer paise (BIGINT).
-- =============================================================================

ALTER TABLE opening_balances
    ADD COLUMN IF NOT EXISTS billing_month VARCHAR(7);

UPDATE opening_balances
SET billing_month = TO_CHAR(as_of_date, 'YYYY-MM')
WHERE billing_month IS NULL;

CREATE INDEX IF NOT EXISTS idx_opening_balances_billing_month
    ON opening_balances (room_id, billing_month);

ALTER TABLE payments
    ADD COLUMN IF NOT EXISTS billing_month VARCHAR(7);

UPDATE payments
SET billing_month = TO_CHAR(paid_at AT TIME ZONE 'UTC', 'YYYY-MM')
WHERE billing_month IS NULL;

CREATE INDEX IF NOT EXISTS idx_payments_room_bucket_month
    ON payments (room_id, bucket, billing_month);

ALTER TABLE refunds
    ADD COLUMN IF NOT EXISTS bucket VARCHAR(20) NOT NULL DEFAULT 'GENERAL';

ALTER TABLE refunds
    ADD COLUMN IF NOT EXISTS billing_month VARCHAR(7);

UPDATE refunds
SET billing_month = TO_CHAR(refunded_at AT TIME ZONE 'UTC', 'YYYY-MM')
WHERE billing_month IS NULL;

ALTER TABLE refunds
    DROP CONSTRAINT IF EXISTS chk_refunds_bucket;

ALTER TABLE refunds
    ADD CONSTRAINT chk_refunds_bucket
    CHECK (bucket IN ('GENERAL', 'RENT', 'ELECTRICITY', 'COOKING', 'PARCEL'));

CREATE INDEX IF NOT EXISTS idx_refunds_room_bucket_month
    ON refunds (room_id, bucket, billing_month);

-- Internal immutable transfers between a member's own category wallets
-- (e.g., move ₹400 from Room Rent advance to Cooking due).
-- Total net room balance effect is strictly 0.
CREATE TABLE IF NOT EXISTS category_transfers (
    id              UUID            PRIMARY KEY,
    room_id         UUID            NOT NULL REFERENCES rooms (id),
    member_id       UUID            NOT NULL REFERENCES members (id),
    from_bucket     VARCHAR(20)     NOT NULL,
    to_bucket       VARCHAR(20)     NOT NULL,
    amount_paise    BIGINT          NOT NULL,
    from_month      VARCHAR(7),
    to_month        VARCHAR(7),
    transfer_date   DATE            NOT NULL,
    note            VARCHAR(500)    NOT NULL,
    status          VARCHAR(20)     NOT NULL DEFAULT 'ACTIVE',
    void_reason     VARCHAR(500),
    voided_at       TIMESTAMPTZ,
    voided_by       UUID            REFERENCES users (id),
    created_by      UUID            NOT NULL REFERENCES users (id),
    created_at      TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_transfers_amount_positive CHECK (amount_paise > 0),
    CONSTRAINT chk_transfers_different_buckets CHECK (from_bucket <> to_bucket),
    CONSTRAINT chk_transfers_from_bucket CHECK (from_bucket IN ('GENERAL', 'RENT', 'ELECTRICITY', 'COOKING', 'PARCEL')),
    CONSTRAINT chk_transfers_to_bucket CHECK (to_bucket IN ('GENERAL', 'RENT', 'ELECTRICITY', 'COOKING', 'PARCEL')),
    CONSTRAINT chk_transfers_status CHECK (status IN ('ACTIVE', 'VOIDED')),
    CONSTRAINT chk_transfers_note_not_blank CHECK (LENGTH(TRIM(note)) > 0),
    CONSTRAINT chk_transfers_void_reason CHECK (status <> 'VOIDED' OR (void_reason IS NOT NULL AND LENGTH(TRIM(void_reason)) > 0))
);

CREATE INDEX IF NOT EXISTS idx_category_transfers_room_member
    ON category_transfers (room_id, member_id, transfer_date DESC);
