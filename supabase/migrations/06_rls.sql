-- =============================================
-- TABLE: profiles
-- =============================================

ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;

-- Users may read their own profile; admins may read all profiles
CREATE POLICY "users can view their own profile"
    ON profiles FOR SELECT
    USING (id = auth.uid() OR get_my_role() = 'admin');

-- Users may update their own profile. Role is set at account creation and never changes.
CREATE POLICY "users can update their own profile"
    ON profiles FOR UPDATE
    USING (id = auth.uid())
    WITH CHECK (id = auth.uid());

-- Admins can update any profile column (e.g. ban a user). Role is immutable after creation.
CREATE POLICY "admins can update profile status"
    ON profiles FOR UPDATE
    USING (get_my_role() = 'admin')
    WITH CHECK (get_my_role() = 'admin');

-- =============================================
-- TABLE: subscription_plans
-- =============================================

ALTER TABLE subscription_plans ENABLE ROW LEVEL SECURITY;

-- Everyone (authenticated) can read active plans.
CREATE POLICY "anyone can view active subscription plans"
    ON subscription_plans FOR SELECT
    USING (is_active = TRUE OR get_my_role() = 'admin');

-- Only admins can create, modify, or deactivate plans
CREATE POLICY "admins can manage subscription plans"
    ON subscription_plans FOR ALL
    USING (get_my_role() = 'admin');

-- =============================================
-- TABLE: host_subscriptions
-- =============================================

ALTER TABLE host_subscriptions ENABLE ROW LEVEL SECURITY;

-- Hosts may view only their own subscription history
CREATE POLICY "host can view their own subscription"
    ON host_subscriptions FOR SELECT
    USING (host_id = auth.uid() OR get_my_role() = 'admin');

-- Only admins may insert or modify subscriptions
CREATE POLICY "admins can manage host subscriptions"
    ON host_subscriptions FOR ALL
    USING (get_my_role() = 'admin');

-- =============================================
-- TABLE: hostels
-- =============================================

ALTER TABLE hostels ENABLE ROW LEVEL SECURITY;

-- Guests (and unauthenticated visitors) may read ACTIVE hostels only
CREATE POLICY "guests can view active hostels"
    ON hostels FOR SELECT
    USING (
        status = 'active'
        OR host_id = auth.uid()
        OR get_my_role() = 'admin'
    );

-- Only users with role = 'host' may insert hostels for themselves.
CREATE POLICY "host can create their own hostels"
    ON hostels FOR INSERT
    WITH CHECK (host_id = auth.uid() AND get_my_role() = 'host');

-- Hosts may update their own hostels but CANNOT touch avg_rating.
-- get_hostel_avg_rating() is SECURITY DEFINER so the correlated lookup is
-- unambiguous and bypasses RLS — the plain subquery approach causes a
-- "more than one row" error when the host has multiple hostels.
CREATE POLICY "host can update their own hostels"
    ON hostels FOR UPDATE
    USING (host_id = auth.uid())
    WITH CHECK (
        host_id    = auth.uid()
        -- Reject any update that changes avg_rating; it is trigger-managed only
        AND avg_rating = get_hostel_avg_rating(id)
    );

-- Hosts may delete their own hostels
CREATE POLICY "host can delete their own hostels"
    ON hostels FOR DELETE
    USING (host_id = auth.uid());

-- Admins have unrestricted access
CREATE POLICY "admins can manage all hostels"
    ON hostels FOR ALL
    USING (get_my_role() = 'admin');

-- =============================================
-- TABLE: hostel_images
-- =============================================

ALTER TABLE hostel_images ENABLE ROW LEVEL SECURITY;

-- Anyone who can see the hostel can see its images
CREATE POLICY "anyone can view images of active hostels"
    ON hostel_images FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM hostels h
            WHERE h.id = hostel_images.hostel_id
              AND (h.status = 'active' OR h.host_id = auth.uid() OR get_my_role() = 'admin')
        )
    );

-- Only the owning host may manage images
CREATE POLICY "host can manage images of their hostels"
    ON hostel_images FOR ALL
    USING (
        EXISTS (
            SELECT 1 FROM hostels h
            WHERE h.id      = hostel_images.hostel_id
              AND h.host_id = auth.uid()
        )
    );

-- =============================================
-- TABLE: room_types
-- =============================================

ALTER TABLE room_types ENABLE ROW LEVEL SECURITY;

-- Guests can read room types belonging to active hostels
CREATE POLICY "guests can view room types of active hostels"
    ON room_types FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM hostels h
            WHERE h.id = room_types.hostel_id
              AND (h.status = 'active' OR h.host_id = auth.uid() OR get_my_role() = 'admin')
        )
    );

-- Hosts may fully manage room types for hostels they own
CREATE POLICY "host can manage their own room types"
    ON room_types FOR ALL
    USING (
        EXISTS (
            SELECT 1 FROM hostels h
            WHERE h.id      = room_types.hostel_id
              AND h.host_id = auth.uid()
        )
    );

-- =============================================
-- TABLE: room_slots
-- =============================================

ALTER TABLE room_slots ENABLE ROW LEVEL SECURITY;

-- Guests can read slots within visible room types
CREATE POLICY "guests can view room slots of active hostels"
    ON room_slots FOR SELECT
    USING (check_host_owns_slot(id) OR get_my_role() = 'admin' OR EXISTS (
        SELECT 1
        FROM room_types rt
        JOIN hostels     h ON h.id = rt.hostel_id
        WHERE rt.id    = room_slots.room_type_id
          AND h.status = 'active'
    ));

-- Only the owning host may manage slots (uses helper to validate ownership chain)
CREATE POLICY "host can manage their own room slots"
    ON room_slots FOR ALL
    USING (check_host_owns_slot(id));

-- =============================================
-- TABLE: slot_bookings
-- =============================================

ALTER TABLE slot_bookings ENABLE ROW LEVEL SECURITY;

-- Guests may only read their own bookings
CREATE POLICY "guests can view their own bookings"
    ON slot_bookings FOR SELECT
    USING (check_booking_owner(id) OR check_host_owns_booking(id) OR get_my_role() = 'admin');

-- Guests may create bookings for themselves only.
-- slot_id IS NOT NULL is required because the column is nullable (SET NULL on delete).
-- check_slot_is_bookable ensures the target slot belongs to an active room type
-- inside an active hostel; guests cannot book against suspended or pending listings.
-- payment_deadline must be NULL at creation; the trigger sets it when the host confirms.
CREATE POLICY "guests can create bookings for themselves"
    ON slot_bookings FOR INSERT
    WITH CHECK (
        guest_id             = auth.uid()
        AND slot_id          IS NOT NULL
        AND status           = 'awaiting_confirmation'
        AND payment_status   = 'pending_verification'
        AND payment_deadline IS NULL
        AND check_slot_is_bookable(slot_id)
    );

-- Guests may update their own booking in two situations:
--   1. status = 'cancelled'  → cancel the booking themselves
--   2. reference_transfer_number → fill in after host confirms and guest pays (status stays 'confirmed')
-- check_guest_booking_is_updatable guards against mutating terminal bookings
--   ('completed', 'rejected', 'cancelled') by reading the pre-update stored status.
-- payment_status is locked by trigger fn_lock_guest_payment_status (not repeated here).
-- payment_deadline is locked by trigger fn_lock_guest_payment_deadline (not repeated here).
-- check_booking_immutable_cols locks slot_id, guest_id, dates, and price.
CREATE POLICY "guest can update their own booking"
    ON slot_bookings FOR UPDATE
    USING (check_booking_owner(id))
    WITH CHECK (
        guest_id           = auth.uid()
        AND (status = 'confirmed' OR status = 'cancelled')
        AND check_guest_booking_is_updatable(id)
        AND check_booking_immutable_cols(id, slot_id, guest_id, check_in, check_out, total_price)
    );

-- Hosts may update status, payment_status, and payment_deadline on bookings for
-- their hostels only. payment_deadline is intentionally left free so hosts can
-- set the real payment window when confirming a booking.
-- check_booking_immutable_cols locks slot_id, guest_id, dates, and price.
CREATE POLICY "host can update status and payment_status of their bookings"
    ON slot_bookings FOR UPDATE
    USING (check_host_owns_booking(id))
    WITH CHECK (
        check_host_owns_booking(id)
        AND check_booking_immutable_cols(id, slot_id, guest_id, check_in, check_out, total_price)
    );

-- Admins have read-only access for monitoring
CREATE POLICY "admins can view all bookings"
    ON slot_bookings FOR SELECT
    USING (get_my_role() = 'admin');

-- =============================================
-- TABLE: slot_blocks
-- =============================================

ALTER TABLE slot_blocks ENABLE ROW LEVEL SECURITY;

-- Only the owning host may read, insert, update, or delete blocks on their slots.
-- WITH CHECK also locks created_by = auth.uid() so a host cannot impersonate
-- another user in the created_by field.
CREATE POLICY "host can manage blocks on their own slots"
    ON slot_blocks FOR ALL
    USING (check_host_owns_slot(slot_id))
    WITH CHECK (
        check_host_owns_slot(slot_id)
        AND created_by = auth.uid()
    );

-- =============================================
-- TABLE: host_payout_accounts
-- =============================================

ALTER TABLE host_payout_accounts ENABLE ROW LEVEL SECURITY;

-- Hosts may only access their own payout accounts.
CREATE POLICY "host can manage their own payout accounts"
    ON host_payout_accounts FOR ALL
    USING (host_id = auth.uid());

-- Admins may view all payout accounts.
CREATE POLICY "admins can view all payout accounts"
    ON host_payout_accounts FOR SELECT
    USING (get_my_role() = 'admin');

-- =============================================
-- TABLE: reviews
-- =============================================

ALTER TABLE reviews ENABLE ROW LEVEL SECURITY;

-- Anyone may read reviews (public trust signal)
CREATE POLICY "anyone can view reviews"
    ON reviews FOR SELECT
    USING (TRUE);

-- Guests may create a review only for their own completed bookings
CREATE POLICY "guests can create a review for their completed bookings"
    ON reviews FOR INSERT
    WITH CHECK (
        guest_id = auth.uid()
        AND can_review_booking(slot_booking_id)
    );

-- Admins may delete reviews (e.g. fraudulent or abusive content)
CREATE POLICY "admins can delete reviews"
    ON reviews FOR DELETE
    USING (get_my_role() = 'admin');
