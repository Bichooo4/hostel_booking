-- =============================================
-- TRIGGER FUNCTION: fn_set_updated_at()
-- =============================================
-- Generic trigger function that sets updated_at = now() on the modified row.
-- Fires BEFORE UPDATE on every table that has an updated_at column.
-- This avoids duplicating the logic across tables.
CREATE OR REPLACE FUNCTION fn_set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$;

-- Bind to: profiles
CREATE TRIGGER trg_profiles_set_updated_at
    BEFORE UPDATE ON profiles
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- Bind to: host_subscriptions
CREATE TRIGGER trg_host_subscriptions_set_updated_at
    BEFORE UPDATE ON host_subscriptions
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- Bind to: hostels
CREATE TRIGGER trg_hostels_set_updated_at
    BEFORE UPDATE ON hostels
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- Bind to: room_types
CREATE TRIGGER trg_room_types_set_updated_at
    BEFORE UPDATE ON room_types
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- Bind to: slot_bookings
CREATE TRIGGER trg_slot_bookings_set_updated_at
    BEFORE UPDATE ON slot_bookings
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- Bind to: host_payout_accounts
CREATE TRIGGER trg_host_payout_accounts_set_updated_at
    BEFORE UPDATE ON host_payout_accounts
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();


-- =============================================
-- TRIGGER FUNCTION: fn_update_hostel_avg_rating()
-- =============================================
-- Recalculates hostels.avg_rating whenever a review is
-- inserted, updated, or deleted.
-- The target hostel is resolved via: reviews → slot_bookings → room_slots
--                                    → room_types → hostels
-- COALESCE(avg, 0) ensures the column is never NULL when there are no reviews.
-- Fires AFTER INSERT OR UPDATE OR DELETE on reviews.
CREATE OR REPLACE FUNCTION fn_update_hostel_avg_rating()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    UPDATE hostels
    SET avg_rating = (
        SELECT COALESCE(ROUND(AVG(r.rating)::numeric, 1), 0)
        FROM reviews        r
        JOIN slot_bookings  sb ON sb.id = r.slot_booking_id
        JOIN room_slots     rs ON rs.id = sb.slot_id
        JOIN room_types     rt ON rt.id = rs.room_type_id
        WHERE rt.hostel_id = hostels.id
    )
    WHERE id = (
        SELECT rt.hostel_id
        FROM slot_bookings sb
        JOIN room_slots    rs ON rs.id = sb.slot_id
        JOIN room_types    rt ON rt.id = rs.room_type_id
        WHERE sb.id = COALESCE(NEW.slot_booking_id, OLD.slot_booking_id)
    );

    RETURN COALESCE(NEW, OLD);
END;
$$;

CREATE TRIGGER trg_reviews_update_hostel_avg_rating
    AFTER INSERT OR UPDATE OR DELETE ON reviews
    FOR EACH ROW EXECUTE FUNCTION fn_update_hostel_avg_rating();

-- =============================================
-- TRIGGER FUNCTION: fn_lock_profile_role()
-- =============================================
-- Prevents role from being changed after account creation.
-- Fires BEFORE UPDATE on profiles.
CREATE OR REPLACE FUNCTION fn_lock_profile_role()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.role != OLD.role THEN
        RAISE EXCEPTION 'Profile role cannot be changed after account creation.';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_profiles_lock_role
    BEFORE UPDATE ON profiles
    FOR EACH ROW EXECUTE FUNCTION fn_lock_profile_role();


-- =============================================
-- TRIGGER FUNCTION: fn_suspend_expired_hostels()
-- =============================================
-- When a host profile transitions to 'banned', all of their
-- hostels that are currently 'active' or 'pending' are moved to 'suspended'.
-- This enforces the business rule that a banned host cannot have
-- visible or operable listings.
-- Fires AFTER UPDATE ON profiles (only when status changes).
CREATE OR REPLACE FUNCTION fn_suspend_expired_hostels()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Only act when the profile status actually changed to a restricted state
    IF NEW.status IN ('banned') AND OLD.status != NEW.status THEN
        UPDATE hostels
        SET    status = 'suspended'
        WHERE  host_id = NEW.id
          AND  status  IN ('active', 'pending');
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_profiles_suspend_expired_hostels
    AFTER UPDATE OF status ON profiles
    FOR EACH ROW EXECUTE FUNCTION fn_suspend_expired_hostels();


-- =============================================
-- TRIGGER FUNCTION: fn_suspend_hostels_on_subscription_expiry()
-- =============================================
-- When a host subscription transitions to 'expired', all of their
-- hostels that are currently 'active' are moved to 'suspended'.
-- 'pending' hostels are left untouched — they were never visible to guests anyway.
-- Fires AFTER UPDATE ON host_subscriptions (only when status changes to 'expired').
CREATE OR REPLACE FUNCTION fn_suspend_hostels_on_subscription_expiry()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF NEW.status = 'expired' AND OLD.status != 'expired' THEN
        UPDATE hostels
        SET    status = 'suspended'
        WHERE  host_id = NEW.host_id
          AND  status  = 'active';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_host_subscriptions_suspend_hostels
    AFTER UPDATE OF status ON host_subscriptions
    FOR EACH ROW EXECUTE FUNCTION fn_suspend_hostels_on_subscription_expiry();


-- =============================================
-- TRIGGER FUNCTION: fn_validate_slot_block_no_booking_overlap()
-- =============================================
-- Prevents a slot_block from being inserted (or having its dates updated)
-- when the targeted slot already has an ACTIVE booking that overlaps the
-- requested date range.
-- "Active" bookings are those with status IN ('awaiting_confirmation', 'confirmed').
-- Overlap condition: block.start_date < booking.check_out
--                AND block.end_date   > booking.check_in
-- Fires BEFORE INSERT OR UPDATE ON slot_blocks.
CREATE OR REPLACE FUNCTION fn_validate_slot_block_no_booking_overlap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM slot_bookings sb
        WHERE sb.slot_id    = NEW.slot_id
          AND sb.status     IN ('awaiting_confirmation', 'confirmed')
          -- Standard date-range overlap check
          AND NEW.start_date < sb.check_out
          AND NEW.end_date   > sb.check_in
    ) THEN
        RAISE EXCEPTION
            'Cannot block slot % from % to %: an active booking overlaps this date range.',
            NEW.slot_id, NEW.start_date, NEW.end_date;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_slot_blocks_no_booking_overlap
    BEFORE INSERT OR UPDATE ON slot_blocks
    FOR EACH ROW EXECUTE FUNCTION fn_validate_slot_block_no_booking_overlap();


-- =============================================
-- TRIGGER FUNCTION: fn_validate_booking_no_overlap()
-- =============================================
-- Prevents a slot_booking from being inserted (or having its dates updated)
-- when the same slot already has an active booking that overlaps the
-- requested date range.
-- "Active" means status NOT IN ('cancelled', 'rejected').
-- Overlap condition: NEW.check_in  < existing.check_out
--                AND NEW.check_out > existing.check_in
-- The current row is excluded from the check on UPDATE (id != NEW.id).
-- Fires BEFORE INSERT OR UPDATE ON slot_bookings.
CREATE OR REPLACE FUNCTION fn_validate_booking_no_overlap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM slot_bookings sb
        WHERE sb.slot_id  = NEW.slot_id
          AND sb.id      != NEW.id  -- exclude the row being updated
          AND sb.status  NOT IN ('cancelled', 'rejected')
          -- Standard date-range overlap check
          AND NEW.check_in  < sb.check_out
          AND NEW.check_out > sb.check_in
    ) THEN
        RAISE EXCEPTION
            'Cannot book slot % from % to %: another active booking overlaps this date range.',
            NEW.slot_id, NEW.check_in, NEW.check_out;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM slot_blocks slb
        WHERE slb.slot_id    = NEW.slot_id
          AND NEW.check_in  < slb.end_date
          AND NEW.check_out > slb.start_date
    ) THEN
        RAISE EXCEPTION
            'Cannot book slot % from % to %: a maintenance block overlaps this date range.',
            NEW.slot_id, NEW.check_in, NEW.check_out;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_slot_bookings_no_overlap
    BEFORE INSERT OR UPDATE ON slot_bookings
    FOR EACH ROW EXECUTE FUNCTION fn_validate_booking_no_overlap();



-- =============================================
-- TRIGGER FUNCTION: fn_lock_guest_booking_status()
-- =============================================
-- Prevents a guest from setting status to 'confirmed' themselves.
-- A guest may only change status to 'cancelled', or keep it as 'confirmed'
-- (e.g. when adding reference_transfer_number). Only a host can confirm a booking.
-- Fires BEFORE UPDATE on slot_bookings.
CREATE OR REPLACE FUNCTION fn_lock_guest_booking_status()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF auth.uid() = OLD.guest_id
        AND NEW.status = 'confirmed'
        AND OLD.status != 'confirmed'
    THEN
        RAISE EXCEPTION 'Guests cannot confirm a booking. Only a host can do that.';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_slot_bookings_lock_guest_status
    BEFORE UPDATE ON slot_bookings
    FOR EACH ROW EXECUTE FUNCTION fn_lock_guest_booking_status();

-- =============================================
-- TRIGGER FUNCTION: fn_lock_guest_payment_status()
-- =============================================
-- Prevents a guest from changing payment_status on their own booking.
-- payment_status is managed exclusively by the host (and the cron job).
-- Fires BEFORE UPDATE on slot_bookings.
CREATE OR REPLACE FUNCTION fn_lock_guest_payment_status()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF auth.uid() = OLD.guest_id
        AND NEW.payment_status != OLD.payment_status
    THEN
        RAISE EXCEPTION 'Guests cannot change payment_status. Only a host can do that.';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_slot_bookings_lock_guest_payment_status
    BEFORE UPDATE ON slot_bookings
    FOR EACH ROW EXECUTE FUNCTION fn_lock_guest_payment_status();

-- =============================================
-- TRIGGER FUNCTION: fn_lock_guest_payment_deadline()
-- =============================================
-- Prevents a guest from changing payment_deadline on their own booking.
-- payment_deadline is set automatically by fn_set_payment_deadline_on_confirm
-- when the host confirms; guests must never touch it.
-- Fires BEFORE UPDATE on slot_bookings.
CREATE OR REPLACE FUNCTION fn_lock_guest_payment_deadline()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF auth.uid() = OLD.guest_id
        AND NEW.payment_deadline IS DISTINCT FROM OLD.payment_deadline
    THEN
        RAISE EXCEPTION 'Guests cannot change payment_deadline.';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_slot_bookings_lock_guest_payment_deadline
    BEFORE UPDATE ON slot_bookings
    FOR EACH ROW EXECUTE FUNCTION fn_lock_guest_payment_deadline();

-- =============================================
-- TRIGGER FUNCTION: fn_enforce_private_room_single_slot()
-- =============================================
-- Enforces the business rule that a room_type with type = 'private' may only
-- ever have exactly ONE slot. For shared rooms, multiple slots (beds) are allowed.
-- Fires BEFORE INSERT on room_slots.
CREATE OR REPLACE FUNCTION fn_enforce_private_room_single_slot()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_room_type room_type_enum;
    v_slot_count int;
BEGIN
    SELECT type INTO v_room_type
    FROM room_types
    WHERE id = NEW.room_type_id;

    IF v_room_type = 'private' THEN
        SELECT COUNT(*) INTO v_slot_count
        FROM room_slots
        WHERE room_type_id = NEW.room_type_id;

        IF v_slot_count >= 1 THEN
            RAISE EXCEPTION
                'Private room type % already has a slot. A private room must have exactly one slot.',
                NEW.room_type_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_room_slots_enforce_private_single
    BEFORE INSERT ON room_slots
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_private_room_single_slot();


-- =============================================
-- TRIGGER FUNCTION: fn_set_payment_deadline_on_confirm()
-- =============================================
-- Automatically sets payment_deadline = now() + 2 hours the moment a host
-- transitions a booking from 'awaiting_confirmation' to 'confirmed'.
-- Fires BEFORE UPDATE on slot_bookings so the value is in NEW before RLS
-- WITH CHECK evaluates it — guests therefore never need to supply this field.
CREATE OR REPLACE FUNCTION fn_set_payment_deadline_on_confirm()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status = 'confirmed' AND OLD.status = 'awaiting_confirmation' THEN
        NEW.payment_deadline = now() + interval '2 hours';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_slot_bookings_set_payment_deadline
    BEFORE UPDATE ON slot_bookings
    FOR EACH ROW EXECUTE FUNCTION fn_set_payment_deadline_on_confirm();


-- =============================================
-- CRON JOBS
-- =============================================
CREATE EXTENSION IF NOT EXISTS pg_cron;

-- =============================================
-- CRON: auto_expire_host_subscriptions
-- =============================================
-- Runs once a day at midnight. Marks any active subscription as 'expired'
-- when its expires_at date has passed.
SELECT cron.schedule(
    'auto_expire_host_subscriptions',
    '0 0 * * *',
    $$
        UPDATE host_subscriptions
        SET    status = 'expired'
        WHERE  status     = 'active'
          AND  expires_at < CURRENT_DATE
    $$
);


-- =============================================
-- CRON: auto_cancel_expired_bookings
-- =============================================
-- Runs every 5 minutes. Cancels any booking that is:
--   - status = 'confirmed'  (host approved, waiting for guest payment)
--   - payment_status = 'pending_verification'  (guest has not paid yet)
--   - payment_deadline IS NOT NULL AND < now()  (deadline was set and has passed)
SELECT cron.schedule(
    'auto_cancel_expired_bookings',
    '*/5 * * * *',
    $$
        UPDATE slot_bookings
        SET    status = 'cancelled'
        WHERE  status           = 'confirmed'
          AND  payment_status   = 'pending_verification'
          AND  payment_deadline IS NOT NULL
          AND  payment_deadline < now()
    $$
);
