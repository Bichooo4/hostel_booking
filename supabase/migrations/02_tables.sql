-- =============================================
-- TABLE: profiles
-- =============================================
-- Every authenticated user has a profile row, created by a trigger on auth.users.
-- role determines permissions & visibility (admin, host, guest).
-- status allows for soft-deleting or banning users without losing their historical data.
CREATE TABLE profiles (
    id          uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    role        user_role        NOT NULL DEFAULT 'guest',
    full_name   varchar(150)     NOT NULL,
    phone       varchar(20)      UNIQUE,
    email       varchar(255)     UNIQUE NOT NULL,
    status      profile_status   NOT NULL DEFAULT 'active',
    created_at  timestamptz      NOT NULL DEFAULT now(),
    updated_at  timestamptz      NOT NULL DEFAULT now()
);

-- =============================================
-- TABLE: subscription_plans
-- =============================================
-- Catalogue of plans an admin can offer to hosts.
CREATE TABLE subscription_plans (
    id               uuid           PRIMARY KEY DEFAULT gen_random_uuid(),
    name             varchar(100)   NOT NULL,
    price_per_month  numeric(10,2)  NOT NULL,
    description      text,
    is_active        boolean        NOT NULL DEFAULT TRUE,
    created_at       timestamptz    NOT NULL DEFAULT now()
);

-- =============================================
-- TABLE: host_subscriptions
-- =============================================
-- Tracks which plan a host is currently subscribed to.
-- A host may have multiple historical rows; only one row is active at a time.
-- after expires_at passes, a trigger will automatically set status to 'expired'.
CREATE TABLE host_subscriptions (
    id          uuid                  PRIMARY KEY DEFAULT gen_random_uuid(),
    host_id     uuid                  NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    plan_id     uuid                  NOT NULL REFERENCES subscription_plans(id) ON DELETE RESTRICT,
    status      subscription_status   NOT NULL DEFAULT 'active',
    starts_at   date                  NOT NULL,
    expires_at  date                  NOT NULL,
    created_at  timestamptz           NOT NULL DEFAULT now(),
    updated_at  timestamptz           NOT NULL DEFAULT now(),

    CONSTRAINT chk_host_sub_dates CHECK (expires_at > starts_at)
);

-- =============================================
-- TABLE: hostels
-- =============================================
-- A hostel listing owned by a host.
-- avg_rating is denormalised from reviews & maintained by trigger.
CREATE TABLE hostels (
    id           uuid           PRIMARY KEY DEFAULT gen_random_uuid(),
    host_id      uuid           NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    name         varchar(150)   NOT NULL UNIQUE,
    description  text,
    country      varchar(100)   NOT NULL,
    city         varchar(100)   NOT NULL,
    address      text           NOT NULL,
    latitude     numeric(10,7)  NOT NULL,
    longitude    numeric(10,7)  NOT NULL,
    status       hostel_status  NOT NULL DEFAULT 'pending',
    avg_rating   numeric(2,1)   NOT NULL DEFAULT 0,
    created_at   timestamptz    NOT NULL DEFAULT now(),
    updated_at   timestamptz    NOT NULL DEFAULT now(),

    -- Calculated by trigger; must stay within the 1–5 rating scale (0 = no reviews yet)
    CONSTRAINT chk_avg_rating CHECK (avg_rating BETWEEN 0 AND 5)
);

-- =============================================
-- TABLE: hostel_images
-- =============================================
-- Photos attached to a hostel.
-- A hostel can have many images, but only one cover image (enforced by unique index).
CREATE TABLE hostel_images (
    id          uuid         PRIMARY KEY DEFAULT gen_random_uuid(),
    hostel_id   uuid         NOT NULL REFERENCES hostels(id) ON DELETE CASCADE,
    url         text         NOT NULL,      
    is_cover    boolean      NOT NULL DEFAULT FALSE,
    created_at  timestamptz  NOT NULL DEFAULT now()
);

-- =============================================
-- TABLE: room_types
-- =============================================
-- Defines a type of room within a hostel.
-- share  → price_per_night is per bed (per slot)
-- private → price_per_night is per room; exactly one slot must exist
-- Booking is always performed per slot regardless of type.
CREATE TABLE room_types (
    id               uuid            PRIMARY KEY DEFAULT gen_random_uuid(),
    hostel_id        uuid            NOT NULL REFERENCES hostels(id) ON DELETE CASCADE,
    type             room_type_enum  NOT NULL,
    name             varchar(100)    NOT NULL UNIQUE,
    description      text,
    price_per_night  numeric(10,2)   NOT NULL,
    is_active        boolean         NOT NULL DEFAULT TRUE,
    created_at       timestamptz     NOT NULL DEFAULT now(),
    updated_at       timestamptz     NOT NULL DEFAULT now()
);

-- =============================================
-- TABLE: room_slots
-- =============================================
-- Individual bookable unit within a room type.
-- share room_type → many slots (beds) allowed.
-- private room_type → exactly one slot allowed (enforced at app & trigger level).
CREATE TABLE room_slots (
    id            uuid         PRIMARY KEY DEFAULT gen_random_uuid(),
    room_type_id  uuid         NOT NULL REFERENCES room_types(id) ON DELETE CASCADE,
    slot_number   int          NOT NULL UNIQUE,
    label         varchar(50)
);

-- =============================================
-- TABLE: slot_bookings
-- =============================================
-- A guest's reservation of a specific slot for a date range.
-- reference_transfer_number is the guest's bank transfer reference; must be unique.
-- Overlapping bookings for the same slot are prevented by a trigger.
-- payment_deadline is used by the auto-cancel cron job.
CREATE TABLE slot_bookings (
    id                        uuid             PRIMARY KEY DEFAULT gen_random_uuid(),
    slot_id                   uuid             REFERENCES room_slots(id) ON DELETE SET NULL,
    guest_id                  uuid             REFERENCES profiles(id) ON DELETE SET NULL,
    status                    booking_status   NOT NULL DEFAULT 'awaiting_confirmation',
    check_in                  date             NOT NULL,
    check_out                 date             NOT NULL,
    total_price               numeric(10,2)    NOT NULL,
    -- Set automatically to now() + 2 hours by trigger when host confirms; NULL until then.
    payment_deadline          timestamptz,
    payment_status            payment_status   NOT NULL DEFAULT 'pending_verification',
    -- Nullable: filled in by the guest after host confirms & guest does the bank transfer.
    reference_transfer_number varchar(255)     UNIQUE,
    created_at                timestamptz      NOT NULL DEFAULT now(),
    updated_at                timestamptz      NOT NULL DEFAULT now(),

    CONSTRAINT chk_booking_dates CHECK (check_out > check_in)
);

-- =============================================
-- TABLE: slot_blocks
-- =============================================
-- A date range during which a slot is administratively blocked (e.g. maintenance, direct booking from the hostel).
-- Inserting a block that overlaps an active booking is prevented by a trigger.
CREATE TABLE slot_blocks (
    id          uuid         PRIMARY KEY DEFAULT gen_random_uuid(),
    slot_id     uuid         NOT NULL REFERENCES room_slots(id) ON DELETE CASCADE,
    created_by  uuid         NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    start_date  date         NOT NULL,
    end_date    date         NOT NULL,
    reason      varchar(255),

    CONSTRAINT chk_block_dates CHECK (end_date > start_date)
);

-- =============================================
-- TABLE: host_payout_accounts
-- =============================================
-- Bank/payout accounts a host has registered for receiving payouts.
CREATE TABLE host_payout_accounts (
    id                   uuid           PRIMARY KEY DEFAULT gen_random_uuid(),
    host_id              uuid           NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    method               varchar(150)   NOT NULL,
    bank_name            varchar(150)   NOT NULL,
    account_holder_name  varchar(150)   NOT NULL,
    IBAN                 varchar(50)    NOT NULL,
    created_at           timestamptz    NOT NULL DEFAULT now(),
    updated_at           timestamptz    NOT NULL DEFAULT now()
);

-- =============================================
-- TABLE: reviews
-- =============================================
-- A guest's rating & comment for a completed booking.
-- One review per booking (enforced by the unique constraint on slot_booking_id).
-- rating must be an integer between 1 and 5 inclusive.
-- Only allowed when booking.status = 'completed' (enforced by can_review_booking trigger).
CREATE TABLE reviews (
    id               uuid         PRIMARY KEY DEFAULT gen_random_uuid(),
    slot_booking_id  uuid         NOT NULL UNIQUE REFERENCES slot_bookings(id) ON DELETE CASCADE,
    guest_id         uuid         NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    rating           int          NOT NULL,
    comment          text,
    created_at       timestamptz  NOT NULL DEFAULT now(),

    CONSTRAINT chk_rating_range CHECK (rating BETWEEN 1 AND 5)
);
