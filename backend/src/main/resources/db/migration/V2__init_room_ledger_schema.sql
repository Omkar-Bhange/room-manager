-- =============================================================================
-- V2: Room Expense & Immutable Ledger Schema (PostgreSQL 18)
-- All monetary amounts are stored as integer paise (BIGINT).
-- Net Balance formula:
--   Opening Balance + Active Charged Shares - Verified Payments + Verified Refunds
--   Positive (+) = member owes manager
--   Zero     (0) = settled
--   Negative (-) = advance credit held by manager (can be offset OR refunded back)
-- =============================================================================

CREATE TABLE rooms (
    id                          UUID            PRIMARY KEY,
    name                        VARCHAR(100)    NOT NULL,
    invite_code                 VARCHAR(16)     NOT NULL,
    monthly_rent_paise          BIGINT          NOT NULL DEFAULT 900000,
    rent_due_day                SMALLINT        NOT NULL DEFAULT 1,
    default_parcel_rate_paise   BIGINT,
    currency                    VARCHAR(3)      NOT NULL DEFAULT 'INR',
    manager_user_id             UUID            NOT NULL REFERENCES users (id),
    created_at                  TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at                  TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_rooms_invite_code UNIQUE (invite_code),
    CONSTRAINT chk_rooms_rent_non_negative CHECK (monthly_rent_paise >= 0),
    CONSTRAINT chk_rooms_due_day CHECK (rent_due_day BETWEEN 1 AND 28),
    CONSTRAINT chk_rooms_parcel_rate CHECK (default_parcel_rate_paise IS NULL OR default_parcel_rate_paise >= 0)
);

CREATE TABLE members (
    id                  UUID            PRIMARY KEY,
    room_id             UUID            NOT NULL REFERENCES rooms (id),
    user_id             UUID            REFERENCES users (id),
    name                VARCHAR(100)    NOT NULL,
    phone               VARCHAR(20),
    role                VARCHAR(20)     NOT NULL,
    in_cooking_group    BOOLEAN         NOT NULL DEFAULT TRUE,
    uses_daily_parcel   BOOLEAN         NOT NULL DEFAULT FALSE,
    is_active           BOOLEAN         NOT NULL DEFAULT TRUE,
    joined_at           TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_members_role CHECK (role IN ('MANAGER', 'MEMBER'))
);

CREATE UNIQUE INDEX uq_members_room_user_active
    ON members (room_id, user_id)
    WHERE user_id IS NOT NULL AND is_active = TRUE;
CREATE INDEX idx_members_room_id ON members (room_id);
CREATE INDEX idx_members_user_id ON members (user_id);

CREATE TABLE opening_balances (
    id                  UUID            PRIMARY KEY,
    room_id             UUID            NOT NULL REFERENCES rooms (id),
    member_id           UUID            NOT NULL REFERENCES members (id),
    category            VARCHAR(20)     NOT NULL,
    amount_paise        BIGINT          NOT NULL,
    as_of_date          DATE            NOT NULL,
    note                VARCHAR(500)    NOT NULL,
    proof_url           TEXT,
    is_locked           BOOLEAN         NOT NULL DEFAULT FALSE,
    confirmed_by_member BOOLEAN         NOT NULL DEFAULT FALSE,
    confirmed_at        TIMESTAMPTZ,
    created_by          UUID            NOT NULL REFERENCES users (id),
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_opening_category CHECK (category IN ('GENERAL', 'RENT', 'ELECTRICITY', 'COOKING', 'PARCEL'))
);

CREATE INDEX idx_opening_balances_room_member ON opening_balances (room_id, member_id);

CREATE TABLE expenses (
    id                  UUID            PRIMARY KEY,
    room_id             UUID            NOT NULL REFERENCES rooms (id),
    created_by          UUID            NOT NULL REFERENCES users (id),
    category            VARCHAR(20)     NOT NULL,
    period_type         VARCHAR(20)     NOT NULL,
    period_label        VARCHAR(32)     NOT NULL,
    title               VARCHAR(200)    NOT NULL,
    total_amount_paise  BIGINT          NOT NULL,
    split_mode          VARCHAR(20)     NOT NULL,
    proof_url           TEXT,
    note                VARCHAR(500),
    expense_date        DATE            NOT NULL,
    status              VARCHAR(20)     NOT NULL DEFAULT 'ACTIVE',
    void_reason         VARCHAR(500),
    voided_at           TIMESTAMPTZ,
    voided_by           UUID            REFERENCES users (id),
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_expenses_category CHECK (category IN ('RENT', 'ELECTRICITY', 'COOKING', 'PARCEL', 'OTHER')),
    CONSTRAINT chk_expenses_period_type CHECK (period_type IN ('MONTHLY', 'WEEKLY', 'DAILY', 'ONE_TIME')),
    CONSTRAINT chk_expenses_total_positive CHECK (total_amount_paise > 0),
    CONSTRAINT chk_expenses_split_mode CHECK (split_mode IN ('EQUAL_SELECTED', 'CUSTOM_AMOUNT', 'SINGLE_MEMBER')),
    CONSTRAINT chk_expenses_status CHECK (status IN ('ACTIVE', 'VOIDED')),
    CONSTRAINT chk_expenses_void_reason CHECK (status <> 'VOIDED' OR (void_reason IS NOT NULL AND LENGTH(TRIM(void_reason)) > 0))
);

-- Prevents accidental duplicate monthly rent generation for the same room and month
CREATE UNIQUE INDEX uq_expenses_active_monthly_rent
    ON expenses (room_id, period_label)
    WHERE category = 'RENT' AND period_type = 'MONTHLY' AND status = 'ACTIVE';
CREATE INDEX idx_expenses_room_date ON expenses (room_id, expense_date DESC);

CREATE TABLE expense_splits (
    id                  UUID            PRIMARY KEY,
    expense_id          UUID            NOT NULL REFERENCES expenses (id),
    room_id             UUID            NOT NULL REFERENCES rooms (id),
    member_id           UUID            NOT NULL REFERENCES members (id),
    category            VARCHAR(20)     NOT NULL,
    share_amount_paise  BIGINT          NOT NULL,
    CONSTRAINT uq_expense_splits_expense_member UNIQUE (expense_id, member_id),
    CONSTRAINT chk_splits_category CHECK (category IN ('RENT', 'ELECTRICITY', 'COOKING', 'PARCEL', 'OTHER')),
    CONSTRAINT chk_splits_amount_positive CHECK (share_amount_paise > 0)
);

CREATE INDEX idx_expense_splits_room_member ON expense_splits (room_id, member_id);

-- Payments: money given by a Member TO the Manager
CREATE TABLE payments (
    id                  UUID            PRIMARY KEY,
    room_id             UUID            NOT NULL REFERENCES rooms (id),
    member_id           UUID            NOT NULL REFERENCES members (id),
    amount_paise        BIGINT          NOT NULL,
    bucket              VARCHAR(20)     NOT NULL DEFAULT 'GENERAL',
    method              VARCHAR(20)     NOT NULL,
    transaction_ref     VARCHAR(120),
    proof_url           TEXT,
    status              VARCHAR(20)     NOT NULL DEFAULT 'PENDING',
    rejection_reason    VARCHAR(500),
    void_reason         VARCHAR(500),
    paid_at             TIMESTAMPTZ     NOT NULL,
    submitted_by        UUID            NOT NULL REFERENCES users (id),
    verified_at         TIMESTAMPTZ,
    verified_by         UUID            REFERENCES users (id),
    note                VARCHAR(500),
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_payments_amount_positive CHECK (amount_paise > 0),
    CONSTRAINT chk_payments_bucket CHECK (bucket IN ('GENERAL', 'RENT', 'ELECTRICITY', 'COOKING', 'PARCEL', 'ADVANCE')),
    CONSTRAINT chk_payments_method CHECK (method IN ('UPI', 'CASH', 'BANK')),
    CONSTRAINT chk_payments_status CHECK (status IN ('PENDING', 'VERIFIED', 'REJECTED', 'VOIDED')),
    CONSTRAINT chk_payments_rejection_reason CHECK (status <> 'REJECTED' OR (rejection_reason IS NOT NULL AND LENGTH(TRIM(rejection_reason)) > 0)),
    CONSTRAINT chk_payments_void_reason CHECK (status <> 'VOIDED' OR (void_reason IS NOT NULL AND LENGTH(TRIM(void_reason)) > 0))
);

CREATE INDEX idx_payments_room_member ON payments (room_id, member_id);
CREATE INDEX idx_payments_room_status ON payments (room_id, status);

-- Refunds / Payouts: money returned by the Manager BACK to a Member
-- (e.g. taking back part/all of an advance deposit, correction, or temporary cash payout)
CREATE TABLE refunds (
    id                  UUID            PRIMARY KEY,
    room_id             UUID            NOT NULL REFERENCES rooms (id),
    member_id           UUID            NOT NULL REFERENCES members (id),
    amount_paise        BIGINT          NOT NULL,
    refund_type         VARCHAR(30)     NOT NULL DEFAULT 'ADVANCE_WITHDRAWAL',
    method              VARCHAR(20)     NOT NULL,
    transaction_ref     VARCHAR(120),
    proof_url           TEXT,
    status              VARCHAR(20)     NOT NULL DEFAULT 'PENDING',
    reason              VARCHAR(500)    NOT NULL,
    rejection_reason    VARCHAR(500),
    void_reason         VARCHAR(500),
    refunded_at         TIMESTAMPTZ     NOT NULL,
    requested_by        UUID            NOT NULL REFERENCES users (id),
    verified_at         TIMESTAMPTZ,
    verified_by         UUID            REFERENCES users (id),
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_refunds_amount_positive CHECK (amount_paise > 0),
    CONSTRAINT chk_refunds_type CHECK (refund_type IN ('ADVANCE_WITHDRAWAL', 'CORRECTION', 'TEMPORARY_PAYOUT')),
    CONSTRAINT chk_refunds_method CHECK (method IN ('UPI', 'CASH', 'BANK')),
    CONSTRAINT chk_refunds_status CHECK (status IN ('PENDING', 'VERIFIED', 'REJECTED', 'VOIDED')),
    CONSTRAINT chk_refunds_reason_not_blank CHECK (LENGTH(TRIM(reason)) > 0),
    CONSTRAINT chk_refunds_rejection_reason CHECK (status <> 'REJECTED' OR (rejection_reason IS NOT NULL AND LENGTH(TRIM(rejection_reason)) > 0)),
    CONSTRAINT chk_refunds_void_reason CHECK (status <> 'VOIDED' OR (void_reason IS NOT NULL AND LENGTH(TRIM(void_reason)) > 0))
);

CREATE INDEX idx_refunds_room_member ON refunds (room_id, member_id);
CREATE INDEX idx_refunds_room_status ON refunds (room_id, status);

CREATE TABLE notifications (
    id              UUID            PRIMARY KEY,
    room_id         UUID            REFERENCES rooms (id),
    user_id         UUID            NOT NULL REFERENCES users (id),
    type            VARCHAR(40)     NOT NULL,
    title           VARCHAR(150)    NOT NULL,
    body            VARCHAR(500)    NOT NULL,
    reference_id    UUID,
    is_read         BOOLEAN         NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ     NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_notifications_user_unread ON notifications (user_id, is_read, created_at DESC);

CREATE TABLE audit_logs (
    id              UUID            PRIMARY KEY,
    room_id         UUID            NOT NULL REFERENCES rooms (id),
    actor_id        UUID            NOT NULL REFERENCES users (id),
    entity_type     VARCHAR(40)     NOT NULL,
    entity_id       UUID            NOT NULL,
    action          VARCHAR(30)     NOT NULL,
    summary         VARCHAR(1000)   NOT NULL,
    created_at      TIMESTAMPTZ     NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_audit_logs_room_created ON audit_logs (room_id, created_at DESC);
