-- Roles a user account can hold; determines access level throughout the app
CREATE TYPE user_role AS ENUM (
    'guest',
    'host',
    'admin'
);


-- Lifecycle state of a user profile; banned affects hostel visibility
CREATE TYPE profile_status AS ENUM (
    'active',
    'banned'
);


-- State of a host's subscription plan
CREATE TYPE subscription_status AS ENUM (
    'active',
    'expired'
);


-- Moderation/approval state of a hostel listing
CREATE TYPE hostel_status AS ENUM (
    'pending',
    'active',
    'rejected',
    'suspended'
);


-- Whether a room is a shared dormitory or a private room;
-- drives pricing logic (per-bed vs per-room) & slot cardinality rules
CREATE TYPE room_type_enum AS ENUM (
    'share',
    'private'
);


-- Full lifecycle of a guest booking:
-- awaiting_confirmation → guest created the booking, waiting for host to confirm or reject
-- confirmed             → host confirmed; payment_deadline is now set, guest must pay within the deadline
-- cancelled             → auto-cancelled (deadline passed) or manually cancelled
-- completed             → stay is done
-- rejected              → host rejected the booking request
CREATE TYPE booking_status AS ENUM (
    'awaiting_confirmation',
    'confirmed',
    'cancelled',
    'completed',
    'rejected'
);


-- Payment verification state for a booking
CREATE TYPE payment_status AS ENUM (
    'pending_verification',
    'verified',
    'rejected'
);
