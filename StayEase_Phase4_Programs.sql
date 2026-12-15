-- STAYEASE: PHASE 4 - APPLIED STORED PROGRAMS IN MYSQL
-- Run this script in the StayEase MySQL database after Phase 3 tables are created.
-- It assumes the Phase 3 table and column names documented in the project report.
-- MySQL 8.0+ recommended.

USE StayEase;

-- SUPPORTING TABLE FOR TRIGGER 2 (payment audit history)
CREATE TABLE IF NOT EXISTS Payment_Audit (
    Audit_ID BIGINT PRIMARY KEY AUTO_INCREMENT,
    Payment_ID INT NOT NULL,
    Old_Status VARCHAR(30),
    New_Status VARCHAR(30),
    Changed_At TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Note VARCHAR(255)
);

DELIMITER $$

-- =========================================================
-- A. CURSOR PROGRAM 1: BOOKING PAYMENT SUMMARY
-- =========================================================
DROP PROCEDURE IF EXISTS sp_cursor_booking_payment_summary$$
CREATE PROCEDURE sp_cursor_booking_payment_summary()
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_booking_id INT;
    DECLARE v_guest_name VARCHAR(201);
    DECLARE v_total DECIMAL(12,2);
    DECLARE v_paid DECIMAL(12,2);

    DECLARE cur_bookings CURSOR FOR
        SELECT b.Booking_ID,
               CONCAT(g.First_Name, ' ', g.Last_Name),
               b.Total_Amount
        FROM Booking b
        JOIN Guest g ON g.Guest_ID = b.Guest_ID
        ORDER BY b.Booking_ID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
         DROP TEMPORARY TABLE IF EXISTS tmp_booking_payment_summary;
         RESIGNAL;
    END;

    DROP TEMPORARY TABLE IF EXISTS tmp_booking_payment_summary;
    CREATE TEMPORARY TABLE tmp_booking_payment_summary (
        Booking_ID INT,
        Guest_Name VARCHAR(201),
        Booking_Amount DECIMAL(12,2),
        Successful_Payment DECIMAL(12,2),
        Outstanding_Balance DECIMAL(12,2)
    );

    OPEN cur_bookings;
    booking_loop: LOOP
        FETCH cur_bookings INTO v_booking_id, v_guest_name, v_total;
        IF v_done = 1 THEN
            LEAVE booking_loop;
        END IF;

        SELECT COALESCE(SUM(Amount), 0)
          INTO v_paid
          FROM Payment
         WHERE Booking_ID = v_booking_id
           AND Payment_Status = 'Successful';

        INSERT INTO tmp_booking_payment_summary
        VALUES (v_booking_id, v_guest_name, v_total, v_paid,
                GREATEST(v_total - v_paid, 0));
    END LOOP;
    CLOSE cur_bookings;

    SELECT * FROM tmp_booking_payment_summary ORDER BY Booking_ID;
END$$

-- =========================================================
-- A. CURSOR PROGRAM 2: ROOM-WISE BOOKING ACTIVITY REPORT
-- =========================================================
DROP PROCEDURE IF EXISTS sp_cursor_room_activity_report$$
CREATE PROCEDURE sp_cursor_room_activity_report()
BEGIN
   DECLARE v_done INT DEFAULT 0;
   DECLARE v_room_id INT;
   DECLARE v_room_number VARCHAR(30);
   DECLARE v_hotel_name VARCHAR(120);
   DECLARE v_status VARCHAR(40);
   DECLARE v_booking_count INT;
   DECLARE v_revenue DECIMAL(12,2);

   DECLARE cur_rooms CURSOR FOR
       SELECT r.Room_ID, r.Room_Number, h.Hotel_Name, r.Room_Status
       FROM Room r
       JOIN Hotel h ON h.Hotel_ID = r.Hotel_ID
       ORDER BY h.Hotel_Name, r.Room_Number;

   DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
   DECLARE EXIT HANDLER FOR SQLEXCEPTION
   BEGIN
        DROP TEMPORARY TABLE IF EXISTS tmp_room_activity;
        RESIGNAL;
   END;

   DROP TEMPORARY TABLE IF EXISTS tmp_room_activity;
   CREATE TEMPORARY TABLE tmp_room_activity (
       Room_ID INT,
       Room_Number VARCHAR(30),
       Hotel_Name VARCHAR(120),
       Current_Status VARCHAR(40),
       Booking_Allocations INT,
       Allocated_Room_Value DECIMAL(12,2)
   );

   OPEN cur_rooms;
   room_loop: LOOP
       FETCH cur_rooms INTO v_room_id, v_room_number, v_hotel_name, v_status;
       IF v_done = 1 THEN
           LEAVE room_loop;
       END IF;

       SELECT COUNT(*), COALESCE(SUM(br.Room_Rate), 0)
         INTO v_booking_count, v_revenue
         FROM Booking_Room br
        WHERE br.Room_ID = v_room_id;

       INSERT INTO tmp_room_activity
       VALUES (v_room_id, v_room_number, v_hotel_name, v_status,
               v_booking_count, v_revenue);
   END LOOP;
   CLOSE cur_rooms;

    SELECT * FROM tmp_room_activity
    ORDER BY Hotel_Name, Room_Number;
END$$

-- =========================================================
-- B. STORED PROCEDURE 1: GET BOOKING PAYMENT SUMMARY
-- =========================================================
DROP PROCEDURE IF EXISTS sp_get_booking_payment_summary$$
CREATE PROCEDURE sp_get_booking_payment_summary(
    IN p_booking_id INT,
    OUT p_total_amount DECIMAL(12,2),
    OUT p_paid_amount DECIMAL(12,2),
    OUT p_balance DECIMAL(12,2)
)
BEGIN
    DECLARE v_found INT DEFAULT 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
         SET p_total_amount = NULL;
         SET p_paid_amount = NULL;
         SET p_balance = NULL;
         RESIGNAL;
    END;

   SET p_total_amount = NULL;
   SET p_paid_amount = NULL;
   SET p_balance = NULL;

   SELECT Total_Amount INTO p_total_amount
     FROM Booking
    WHERE Booking_ID = p_booking_id;

   SELECT COALESCE(SUM(Amount), 0) INTO p_paid_amount
     FROM Payment
    WHERE Booking_ID = p_booking_id
      AND Payment_Status = 'Successful';

   IF p_total_amount IS NULL THEN
       SIGNAL SQLSTATE '45000'
           SET MESSAGE_TEXT = 'Booking ID does not exist';
   END IF;

    SET p_balance = GREATEST(p_total_amount - p_paid_amount, 0);
END$$
-- =========================================================
-- B. STORED PROCEDURE 2: CANCEL A BOOKING
-- =========================================================
DROP PROCEDURE IF EXISTS sp_cancel_booking$$
CREATE PROCEDURE sp_cancel_booking(
    IN p_booking_id INT,
    IN p_reason VARCHAR(255),
    OUT p_result VARCHAR(255)
)
BEGIN
    DECLARE v_status VARCHAR(30);
    DECLARE v_refund DECIMAL(12,2) DEFAULT 0;
    DECLARE v_cancellation_id INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
         ROLLBACK;
         SET p_result = 'Cancellation failed; transaction rolled back.';
         RESIGNAL;
    END;

    START TRANSACTION;

    SELECT Booking_Status INTO v_status
      FROM Booking
     WHERE Booking_ID = p_booking_id
     FOR UPDATE;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Booking ID does not exist';
    END IF;

    IF v_status = 'Cancelled' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Booking is already cancelled';
    END IF;

    IF EXISTS (SELECT 1 FROM Cancellation WHERE Booking_ID = p_booking_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cancellation record already exists for this booking';
    END IF;

    SELECT COALESCE(SUM(Amount), 0) INTO v_refund
      FROM Payment
     WHERE Booking_ID = p_booking_id
       AND Payment_Status = 'Successful';

    SELECT COALESCE(MAX(Cancellation_ID), 0) + 1
      INTO v_cancellation_id
      FROM Cancellation;

    INSERT INTO Cancellation
        (Cancellation_ID, Booking_ID, Cancellation_Date, Reason,
         Refund_Amount, Cancellation_Status)
    VALUES
        (v_cancellation_id, p_booking_id, CURRENT_TIMESTAMP, p_reason,
         v_refund, 'Processed');

    UPDATE Booking
       SET Booking_Status = 'Cancelled'
     WHERE Booking_ID = p_booking_id;

    COMMIT;
    SET p_result = CONCAT('Booking ', p_booking_id,
                          ' cancelled. Recorded refund: ', FORMAT(v_refund, 2));
END$$

-- =========================================================
-- C. FUNCTION 1: CALCULATE STAY DURATION IN NIGHTS
-- =========================================================
DROP FUNCTION IF EXISTS fn_booking_nights$$
CREATE FUNCTION fn_booking_nights(p_booking_id INT)
RETURNS INT
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_check_in DATE;
    DECLARE v_check_out DATE;
    DECLARE EXIT HANDLER FOR NOT FOUND RETURN NULL;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION RETURN NULL;

    SELECT Check_In, Check_Out
      INTO v_check_in, v_check_out
      FROM Booking
     WHERE Booking_ID = p_booking_id;

    IF v_check_in IS NULL OR v_check_out IS NULL
       OR v_check_out <= v_check_in THEN
        RETURN NULL;
    END IF;

    RETURN DATEDIFF(v_check_out, v_check_in);
END$$

-- =========================================================
-- C. FUNCTION 2: CALCULATE OUTSTANDING BOOKING BALANCE
-- =========================================================
DROP FUNCTION IF EXISTS fn_booking_balance$$
CREATE FUNCTION fn_booking_balance(p_booking_id INT)
RETURNS DECIMAL(12,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(12,2);
    DECLARE v_paid DECIMAL(12,2) DEFAULT 0;
    DECLARE EXIT HANDLER FOR NOT FOUND RETURN NULL;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION RETURN NULL;

    SELECT Total_Amount INTO v_total
      FROM Booking
     WHERE Booking_ID = p_booking_id;

    SELECT COALESCE(SUM(Amount), 0) INTO v_paid
      FROM Payment
     WHERE Booking_ID = p_booking_id
       AND Payment_Status = 'Successful';

    RETURN GREATEST(v_total - v_paid, 0);
END$$

-- =========================================================
-- D. TRIGGER 1: VALIDATE NEW BOOKING
-- =========================================================
DROP TRIGGER IF EXISTS trg_validate_booking_before_insert$$
CREATE TRIGGER trg_validate_booking_before_insert
BEFORE INSERT ON Booking
FOR EACH ROW
BEGIN
    IF NEW.Check_In IS NULL OR NEW.Check_Out IS NULL
       OR NEW.Check_Out <= NEW.Check_In THEN
        SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Check-out date must be later than check-in date';
    END IF;

    IF NEW.Guest_Count <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Guest count must be greater than zero';
    END IF;

    IF NEW.Total_Amount < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Booking amount cannot be negative';
    END IF;
END$$

-- =========================================================
-- D. TRIGGER 2: AUDIT PAYMENT STATUS CHANGES
-- =========================================================
DROP TRIGGER IF EXISTS trg_payment_status_audit_after_update$$
CREATE TRIGGER trg_payment_status_audit_after_update
AFTER UPDATE ON Payment
FOR EACH ROW
BEGIN
    IF NOT (OLD.Payment_Status <=> NEW.Payment_Status) THEN
        INSERT INTO Payment_Audit
             (Payment_ID, Old_Status, New_Status, Changed_At, Note)
        VALUES
             (NEW.Payment_ID, OLD.Payment_Status, NEW.Payment_Status,
              CURRENT_TIMESTAMP, 'Payment status changed automatically');
    END IF;
END$$

DELIMITER ;

-- =========================================================
-- EXECUTION / DEMONSTRATION COMMANDS
-- Run these individually after creating the programs.
-- =========================================================

-- Cursor 1:
-- CALL sp_cursor_booking_payment_summary();

-- Cursor 2:
-- CALL sp_cursor_room_activity_report();

-- Procedure 1:
-- SET @total = 0; SET @paid = 0; SET @balance = 0;
-- CALL sp_get_booking_payment_summary(5001, @total, @paid, @balance);
-- SELECT @total AS Booking_Amount, @paid AS Paid_Amount, @balance AS Balance;

-- Procedure 2: use a valid booking that has not already been cancelled.
-- SET @result = '';
-- CALL sp_cancel_booking(5001, 'Customer requested cancellation', @result);
-- SELECT @result AS Result;
-- Function 1:
-- SELECT fn_booking_nights(5001) AS Stay_Nights;

-- Function 2:
-- SELECT fn_booking_balance(5001) AS Outstanding_Balance;

-- Trigger 1: valid insert test requires a new unused Booking_ID and valid Guest_ID/Hotel_ID.
-- INSERT INTO Booking
-- (Booking_ID, Guest_ID, Hotel_ID, Booking_Date, Check_In, Check_Out,
-- Guest_Count, Booking_Status, Total_Amount, Special_Request)
-- VALUES
-- (5010, 1, 1, CURRENT_TIMESTAMP, '2027-01-10', '2027-01-12',
-- 2, 'Confirmed', 5000, 'Trigger demonstration');

-- Trigger 2: update an existing payment status to a different value.
-- UPDATE Payment SET Payment_Status = 'Pending' WHERE Payment_ID = 9001;
-- SELECT * FROM Payment_Audit WHERE Payment_ID = 9001 ORDER BY Audit_ID DESC;

-- IMPORTANT TEST NOTES:
-- 1. Do not run the cancellation demonstration repeatedly for the same Booking_ID.
-- 2. The Phase 3 sample already contains Cancellation for Booking_ID 5002.
-- 3. Trigger 1 rejects invalid dates/count/amount automatically.
-- 4. Trigger 2 writes only when Payment_Status actually changes.
-- 5. Payment_Audit is an additional support table introduced in Phase 4 for audit history.
