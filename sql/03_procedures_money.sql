-- Thứ tự chạy: chạy sau 01_schema.sql, 06_seed.sql, 02_functions.sql và 02_triggers.sql
-- (03_procedures_admin.sql không bắt buộc).
-- Các thủ tục giao dịch tiền mặt: nạp tiền (sp_deposit) và rút tiền (sp_withdraw).

USE bank_db;

DELIMITER $$

-- 1) sp_deposit (FR3, FR5)
-- Mục đích: Nạp tiền vào tài khoản và ghi nhận lịch sử biến động số dư trong cùng một giao dịch nguyên tử.
-- Tham số:
--   p_actor_id          : ID người thực hiện
--   p_account_number    : Số tài khoản nhận tiền
--   p_amount            : Số tiền nạp (> 0, đơn vị nhỏ nhất)
--   OUT p_entry_no      : Số thứ tự dòng lịch sử vừa tạo
--   OUT p_balance_after : Số dư sau khi nạp
-- Quyền cần có: ('DEPOSIT', 'CREATE')
DROP PROCEDURE IF EXISTS sp_deposit$$
CREATE PROCEDURE sp_deposit(
    IN  p_actor_id       INT,
    IN  p_account_number VARCHAR(20),
    IN  p_amount         BIGINT,
    OUT p_entry_no       INT,
    OUT p_balance_after  BIGINT
)
BEGIN
    DECLARE v_balance  BIGINT DEFAULT NULL;
    DECLARE v_entry_no INT;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_balance = NULL;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- Kiểm tra quyền và đầu vào trước giao dịch
    IF fn_has_permission(p_actor_id, 'DEPOSIT', 'CREATE') = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'AUTH: permission denied';
    END IF;

    IF p_amount IS NULL OR p_amount <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: amount must be positive';
    END IF;

    IF p_account_number IS NULL OR TRIM(p_account_number) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: account not found';
    END IF;

    START TRANSACTION;
        -- Khóa dòng tài khoản trước khi tính entry_no và cập nhật số dư
        SELECT balance INTO v_balance
        FROM ACCOUNT
        WHERE account_number = p_account_number
        FOR UPDATE;

        IF v_balance IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: account not found';
        END IF;

        SELECT COALESCE(MAX(entry_no), 0) + 1 INTO v_entry_no
        FROM BALANCE_HISTORY
        WHERE account_number = p_account_number;

        -- Mọi thay đổi số dư ACCOUNT và ghi nhận BALANCE_HISTORY nằm trong cùng một giao dịch (FR5).
        -- Không tự kiểm tra trạng thái ACTIVE ở đây: để trigger BR4 (trg_bh_before_insert_active) tự chặn.
        INSERT INTO BALANCE_HISTORY (
            account_number, entry_no, entry_type, change_amount,
            balance_before, balance_after, transfer_id
        ) VALUES (
            p_account_number, v_entry_no, 'DEPOSIT', p_amount,
            v_balance, v_balance + p_amount, NULL
        );

        UPDATE ACCOUNT
        SET balance = v_balance + p_amount
        WHERE account_number = p_account_number;

        SET p_entry_no = v_entry_no;
        SET p_balance_after = v_balance + p_amount;
    COMMIT;
END$$

-- 2) sp_withdraw (FR3, FR5)
-- Mục đích: Rút tiền từ tài khoản và ghi nhận lịch sử biến động số dư trong cùng một giao dịch nguyên tử.
-- Tham số:
--   p_actor_id          : ID người thực hiện
--   p_account_number    : Số tài khoản rút tiền
--   p_amount            : Số tiền rút (> 0, đơn vị nhỏ nhất)
--   OUT p_entry_no      : Số thứ tự dòng lịch sử vừa tạo
--   OUT p_balance_after : Số dư sau khi rút
-- Quyền cần có: ('WITHDRAW', 'CREATE')
DROP PROCEDURE IF EXISTS sp_withdraw$$
CREATE PROCEDURE sp_withdraw(
    IN  p_actor_id       INT,
    IN  p_account_number VARCHAR(20),
    IN  p_amount         BIGINT,
    OUT p_entry_no       INT,
    OUT p_balance_after  BIGINT
)
BEGIN
    DECLARE v_balance  BIGINT DEFAULT NULL;
    DECLARE v_entry_no INT;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_balance = NULL;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- Kiểm tra quyền và đầu vào trước giao dịch
    IF fn_has_permission(p_actor_id, 'WITHDRAW', 'CREATE') = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'AUTH: permission denied';
    END IF;

    IF p_amount IS NULL OR p_amount <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: amount must be positive';
    END IF;

    IF p_account_number IS NULL OR TRIM(p_account_number) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: account not found';
    END IF;

    START TRANSACTION;
        -- Khóa dòng tài khoản trước khi kiểm tra số dư và tính entry_no
        SELECT balance INTO v_balance
        FROM ACCOUNT
        WHERE account_number = p_account_number
        FOR UPDATE;

        IF v_balance IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: account not found';
        END IF;

        IF v_balance < p_amount THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'STATE: insufficient funds';
        END IF;

        SELECT COALESCE(MAX(entry_no), 0) + 1 INTO v_entry_no
        FROM BALANCE_HISTORY
        WHERE account_number = p_account_number;

        -- Mọi thay đổi số dư ACCOUNT và ghi nhận BALANCE_HISTORY nằm trong cùng một giao dịch (FR5).
        -- Tài khoản không ACTIVE vẫn để trigger BR4 (trg_bh_before_insert_active) tự chặn.
        INSERT INTO BALANCE_HISTORY (
            account_number, entry_no, entry_type, change_amount,
            balance_before, balance_after, transfer_id
        ) VALUES (
            p_account_number, v_entry_no, 'WITHDRAW', p_amount,
            v_balance, v_balance - p_amount, NULL
        );

        UPDATE ACCOUNT
        SET balance = v_balance - p_amount
        WHERE account_number = p_account_number;

        SET p_entry_no = v_entry_no;
        SET p_balance_after = v_balance - p_amount;
    COMMIT;
END$$

DELIMITER ;
