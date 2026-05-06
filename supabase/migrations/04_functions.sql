-- =============================================
-- FUNCTION: check_host_owns_slot(slot_id uuid)
-- =============================================
-- Returns TRUE when the currently authenticated user is the host who owns
-- the hostel that contains the given slot.
-- Traverses: room_slots → room_types → hostels
--
-- Used in:
--   - room_slots policies  (host CRUD)
--   - slot_blocks policies (insert / update / delete)
--   - room_types policies  (host CRUD)
CREATE OR REPLACE FUNCTION check_host_owns_slot(p_slot_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1
        FROM room_slots   rs
        JOIN room_types   rt ON rt.id = rs.room_type_id
        JOIN hostels       h ON h.id  = rt.hostel_id
        WHERE rs.id    = p_slot_id
          AND h.host_id = auth.uid()
    );
END;
$$;


-- =============================================
-- FUNCTION: check_booking_owner(booking_id uuid)
-- =============================================
-- Returns TRUE when the currently authenticated user is the guest who created
-- the booking (i.e. slot_bookings.guest_id = auth.uid()).
--
-- Used in:
--   - slot_bookings: guest select / guest-can-view-own-bookings policy
CREATE OR REPLACE FUNCTION check_booking_owner(p_booking_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1
        FROM slot_bookings
        WHERE id       = p_booking_id
          AND guest_id = auth.uid()
    );
END;
$$;


-- =============================================
-- FUNCTION: check_host_owns_booking(booking_id uuid)
-- =============================================
-- Returns TRUE when the booking belongs to a slot that belongs to a room type
-- that belongs to a hostel owned by the currently authenticated host.
-- Traverses: slot_bookings → room_slots → room_types → hostels
--
-- Used in:
--   - slot_bookings: host select / host update (status, payment_status) policies
CREATE OR REPLACE FUNCTION check_host_owns_booking(p_booking_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1
        FROM slot_bookings sb
        JOIN room_slots    rs ON rs.id = sb.slot_id
        JOIN room_types    rt ON rt.id = rs.room_type_id
        JOIN hostels        h ON h.id  = rt.hostel_id
        WHERE sb.id    = p_booking_id
          AND h.host_id = auth.uid()
    );
END;
$$;


-- =============================================
-- FUNCTION: get_hostel_avg_rating(hostel_id uuid)
-- =============================================
-- Returns the CURRENT avg_rating of a hostel, bypassing RLS.
-- Used in the hostels UPDATE RLS policy to prevent a host from manually writing
-- a different avg_rating value. The subquery approach in policy expressions is
-- ambiguous when both inner and outer tables share the same name — this function
-- eliminates that ambiguity entirely.
--
-- Used in:
--   - hostels: "host can update their own hostels" WITH CHECK
CREATE OR REPLACE FUNCTION get_hostel_avg_rating(p_hostel_id uuid)
RETURNS numeric
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_avg numeric;
BEGIN
    SELECT avg_rating INTO v_avg FROM hostels WHERE id = p_hostel_id;
    RETURN v_avg;
END;
$$;


-- =============================================
-- FUNCTION: get_my_role()
-- =============================================
-- Returns the user_role of the currently authenticated user, bypassing RLS.
-- Used everywhere an admin check is needed: get_my_role() = 'admin'.
-- SECURITY DEFINER avoids re-entering RLS when querying profiles from within
-- a profiles policy.
--
-- Used in:
--   - all tables: admin gate  (get_my_role() = 'admin')
--   - profiles:   "users can update their own profile" WITH CHECK
CREATE OR REPLACE FUNCTION get_my_role()
RETURNS user_role
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_role user_role;
BEGIN
    SELECT role INTO v_role FROM profiles WHERE id = auth.uid();
    RETURN v_role;
END;
$$;


-- =============================================
-- FUNCTION: can_review_booking(booking_id uuid)
-- =============================================
-- Returns TRUE when BOTH conditions hold:
--   1. The booking was made by the currently authenticated user (guest).
--   2. The booking status is 'completed'.
-- This prevents fake reviews.
--
-- Used in:
--   - reviews: insert policy
CREATE OR REPLACE FUNCTION can_review_booking(p_booking_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1
        FROM slot_bookings
        WHERE id       = p_booking_id
          AND guest_id = auth.uid()
          AND status   = 'completed'
    );
END;
$$;


-- =============================================
-- FUNCTION: check_booking_immutable_cols(...)
-- =============================================
-- Returns TRUE when the five columns that must never change after a booking
-- is created still match the values currently stored in the database.
-- payment_deadline is intentionally excluded so hosts can set it on confirmation.
-- slot_id and guest_id use IS NOT DISTINCT FROM for NULL-safe comparison
-- (they become NULL when the referenced entity is deleted).
-- Used in slot_bookings UPDATE policies for both guest and host.
CREATE OR REPLACE FUNCTION check_booking_immutable_cols(
    p_booking_id  uuid,
    p_slot_id     uuid,
    p_guest_id    uuid,
    p_check_in    date,
    p_check_out   date,
    p_total_price numeric
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1
        FROM slot_bookings
        WHERE id            = p_booking_id
          AND slot_id       IS NOT DISTINCT FROM p_slot_id
          AND guest_id      IS NOT DISTINCT FROM p_guest_id
          AND check_in      = p_check_in
          AND check_out     = p_check_out
          AND total_price   = p_total_price
    );
END;
$$;


-- =============================================
-- FUNCTION: check_slot_is_bookable(slot_id uuid)
-- =============================================
-- Returns TRUE when the slot exists, its room type is active (is_active = TRUE),
-- and its hostel is publicly active (status = 'active').
-- Used in the guest INSERT policy for slot_bookings to prevent bookings against
-- suspended, pending, or deactivated hostel resources.
CREATE OR REPLACE FUNCTION check_slot_is_bookable(p_slot_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1
        FROM room_slots rs
        JOIN room_types rt ON rt.id = rs.room_type_id
        JOIN hostels     h  ON h.id  = rt.hostel_id
        WHERE rs.id        = p_slot_id
          AND rt.is_active = TRUE
          AND h.status     = 'active'
    );
END;
$$;


-- =============================================
-- FUNCTION: check_guest_booking_is_updatable(booking_id uuid)
-- =============================================
-- Returns TRUE when the booking's CURRENT (pre-update) status is one that
-- a guest is allowed to act on: 'awaiting_confirmation' or 'confirmed'.
-- This prevents guests from mutating terminal bookings ('completed', 'rejected',
-- 'cancelled') even though the NEW status they are writing satisfies the
-- guest UPDATE WITH CHECK expression.
CREATE OR REPLACE FUNCTION check_guest_booking_is_updatable(p_booking_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1
        FROM slot_bookings
        WHERE id     = p_booking_id
          AND status IN ('awaiting_confirmation', 'confirmed')
    );
END;
$$;
