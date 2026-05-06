-- =============================================
-- TABLE: host_subscriptions
-- =============================================

-- Speeds up "find subscriptions for this host" queries and FK lookups
CREATE INDEX idx_host_subscriptions_host_id
    ON host_subscriptions (host_id);

-- Allows fast filtering by subscription lifecycle state
CREATE INDEX idx_host_subscriptions_status
    ON host_subscriptions (status);

-- Enforces that a host cannot hold more than one active subscription at a time
CREATE UNIQUE INDEX idx_host_subscriptions_single_active
    ON host_subscriptions (host_id)
    WHERE status = 'active';

-- =============================================
-- TABLE: hostels
-- =============================================

-- Core ownership join: every host-scoped query filters by host_id
CREATE INDEX idx_hostels_host_id
    ON hostels (host_id);

-- Guest browsing always filters by status = 'active'
CREATE INDEX idx_hostels_status
    ON hostels (status);

-- =============================================
-- TABLE: hostel_images
-- =============================================

-- All image lookups are scoped to a hostel
CREATE INDEX idx_hostel_images_hostel_id
    ON hostel_images (hostel_id);

-- Enforces that a hostel cannot have more than one cover image at a time
CREATE UNIQUE INDEX idx_hostel_images_single_cover
    ON hostel_images (hostel_id)
    WHERE is_cover = TRUE;

-- =============================================
-- TABLE: room_types
-- =============================================

-- Room types are always queried within the context of a hostel
CREATE INDEX idx_room_types_hostel_id
    ON room_types (hostel_id);

-- =============================================
-- TABLE: room_slots
-- =============================================

-- Slots are always queried within a room type; also FK target for bookings
CREATE INDEX idx_room_slots_room_type_id
    ON room_slots (room_type_id);

-- =============================================
-- TABLE: slot_bookings
-- =============================================

-- Availability checks: find all bookings for a given slot and date range
CREATE INDEX idx_slot_bookings_slot_id
    ON slot_bookings (slot_id);

-- Guest dashboard: "my bookings" query
CREATE INDEX idx_slot_bookings_guest_id
    ON slot_bookings (guest_id);

-- Status-based filtering (awaiting_confirmation, confirmed, completed, etc.)
CREATE INDEX idx_slot_bookings_status
    ON slot_bookings (status);

-- Date-range availability and calendar queries
CREATE INDEX idx_slot_bookings_check_in
    ON slot_bookings (check_in);

CREATE INDEX idx_slot_bookings_check_out
    ON slot_bookings (check_out);

-- Auto-cancel cron: finds confirmed bookings whose payment deadline has passed
-- Filtered to status = 'confirmed' because that is the state targeted by the cron job
CREATE INDEX idx_slot_bookings_payment_deadline
    ON slot_bookings (payment_deadline)
    WHERE status = 'confirmed';

-- =============================================
-- TABLE: slot_blocks
-- =============================================

-- Block lookup by slot (overlap checks)
CREATE INDEX idx_slot_blocks_slot_id
    ON slot_blocks (slot_id);

-- =============================================
-- TABLE: host_payout_accounts
-- =============================================

-- Payout accounts are always fetched by host
CREATE INDEX idx_host_payout_accounts_host_id
    ON host_payout_accounts (host_id);

-- =============================================
-- TABLE: reviews
-- =============================================

-- Reviews are looked up via booking; also enforces uniqueness (already a UNIQUE constraint, index implicit)
-- Needed by the avg_rating trigger to aggregate reviews per hostel efficiently
CREATE INDEX idx_reviews_slot_booking_id
    ON reviews (slot_booking_id);
