-- =============================================================================
-- V3: Profile Avatar, Push Device Tokens, Room Duties (Water/Garbage),
--     24-Hour Notice Board, and WhatsApp-Style Polls (PostgreSQL 18)
-- =============================================================================

ALTER TABLE users
    ADD COLUMN IF NOT EXISTS avatar_url TEXT;

-- Mobile/Web Push Notification tokens (FCM)
CREATE TABLE device_tokens (
    id          UUID            PRIMARY KEY,
    user_id     UUID            NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    fcm_token   VARCHAR(512)    NOT NULL,
    platform    VARCHAR(20)     NOT NULL,
    created_at  TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_device_tokens_token UNIQUE (fcm_token),
    CONSTRAINT chk_device_tokens_platform CHECK (platform IN ('ANDROID', 'IOS', 'WEB'))
);

CREATE INDEX idx_device_tokens_user_id ON device_tokens (user_id);

-- Circular Duty Queue (shared engine for daily WATER and weekly Sunday GARBAGE)
CREATE TABLE duty_queue (
    id          UUID            PRIMARY KEY,
    room_id     UUID            NOT NULL REFERENCES rooms (id),
    duty_type   VARCHAR(20)     NOT NULL,
    member_id   UUID            NOT NULL REFERENCES members (id),
    position    INTEGER         NOT NULL,
    is_active   BOOLEAN         NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_duty_queue_room_type_member UNIQUE (room_id, duty_type, member_id),
    CONSTRAINT chk_duty_queue_type CHECK (duty_type IN ('WATER', 'GARBAGE')),
    CONSTRAINT chk_duty_queue_position CHECK (position >= 0)
);

CREATE INDEX idx_duty_queue_room_type_pos ON duty_queue (room_id, duty_type, position);

CREATE TABLE duty_logs (
    id                  UUID            PRIMARY KEY,
    room_id             UUID            NOT NULL REFERENCES rooms (id),
    duty_type           VARCHAR(20)     NOT NULL,
    scheduled_member_id UUID            NOT NULL REFERENCES members (id),
    actual_member_id    UUID            REFERENCES members (id),
    duty_date           DATE            NOT NULL,
    status              VARCHAR(20)     NOT NULL,
    note                VARCHAR(500),
    marked_by           UUID            NOT NULL REFERENCES users (id),
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_duty_logs_type CHECK (duty_type IN ('WATER', 'GARBAGE')),
    CONSTRAINT chk_duty_logs_status CHECK (status IN ('DONE', 'SKIPPED_ABSENT'))
);

CREATE INDEX idx_duty_logs_room_type_date ON duty_logs (room_id, duty_type, duty_date DESC, created_at DESC);

-- 24-Hour Notice Board
CREATE TABLE notices (
    id                  UUID            PRIMARY KEY,
    room_id             UUID            NOT NULL REFERENCES rooms (id),
    author_member_id    UUID            NOT NULL REFERENCES members (id),
    message             VARCHAR(1000)   NOT NULL,
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    expires_at          TIMESTAMPTZ     NOT NULL,
    CONSTRAINT chk_notices_message_not_blank CHECK (LENGTH(TRIM(message)) > 0)
);

CREATE INDEX idx_notices_room_expires ON notices (room_id, expires_at DESC);

-- WhatsApp-Style Polls & Voting
CREATE TABLE polls (
    id                      UUID            PRIMARY KEY,
    room_id                 UUID            NOT NULL REFERENCES rooms (id),
    created_by_member_id    UUID            NOT NULL REFERENCES members (id),
    question                VARCHAR(300)    NOT NULL,
    allow_multiple          BOOLEAN         NOT NULL DEFAULT FALSE,
    is_closed               BOOLEAN         NOT NULL DEFAULT FALSE,
    expires_at              TIMESTAMPTZ,
    created_at              TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_polls_question_not_blank CHECK (LENGTH(TRIM(question)) > 0)
);

CREATE INDEX idx_polls_room_created ON polls (room_id, created_at DESC);

CREATE TABLE poll_options (
    id          UUID            PRIMARY KEY,
    poll_id     UUID            NOT NULL REFERENCES polls (id) ON DELETE CASCADE,
    option_text VARCHAR(200)    NOT NULL,
    position    INTEGER         NOT NULL,
    CONSTRAINT chk_poll_options_text_not_blank CHECK (LENGTH(TRIM(option_text)) > 0)
);

CREATE INDEX idx_poll_options_poll_pos ON poll_options (poll_id, position);

CREATE TABLE poll_votes (
    id          UUID            PRIMARY KEY,
    poll_id     UUID            NOT NULL REFERENCES polls (id) ON DELETE CASCADE,
    option_id   UUID            NOT NULL REFERENCES poll_options (id) ON DELETE CASCADE,
    member_id   UUID            NOT NULL REFERENCES members (id),
    voted_at    TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_poll_votes_unique UNIQUE (poll_id, option_id, member_id)
);

CREATE INDEX idx_poll_votes_poll ON poll_votes (poll_id);
