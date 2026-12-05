-- Thứ tự chạy: chạy sau 01_schema.sql, 06_seed.sql, 02_functions.sql và 02_triggers.sql.
-- Các thủ tục quản trị: đăng ký người dùng, mở tài khoản, đổi trạng thái tài khoản, gán vai trò.

USE bank_db;

DELIMITER $$

-- 1) sp_register_user (FR1)
-- Mục đích: Tạo người dùng mới và tự động gán vai trò CUSTOMER trong một giao dịch nguyên tử.
-- Tham số:
--   p_actor_id      : ID người thực hiện
--   p_full_name     : Họ tên người dùng
--   p_email         : Email (ràng buộc UNIQUE BR10)
--   p_phone         : Số điện thoại (ràng buộc UNIQUE BR10)
--   p_password_hash : Chuỗi mật khẩu đã băm (tầng ứng dụng băm trước khi truyền vào, đúng với NFR3)
--   OUT p_user_id   : ID người dùng vừa tạo
-- Quyền cần có: ('USER', 'MANAGE')
DROP PROCEDURE IF EXISTS sp_register_user$$
CREATE PROCEDURE sp_register_user(
    IN  p_actor_id      INT,
    IN  p_full_name     VARCHAR(100),
    IN  p_email         VARCHAR(100),
    IN  p_phone         VARCHAR(15),
    IN  p_password_hash VARCHAR(255),
    OUT p_user_id       INT
)
BEGIN
    DECLARE v_customer_role_id INT DEFAULT NULL;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- Kiểm tra quyền trước giao dịch
    IF fn_has_permission(p_actor_id, 'USER', 'MANAGE') = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'AUTH: permission denied';
    END IF;

    -- Kiểm tra đầu vào bắt buộc (không kiểm tra trùng email/phone để UNIQUE BR10 tự báo lỗi)
    IF p_full_name IS NULL OR TRIM(p_full_name) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: full_name is required';
    END IF;
    IF p_email IS NULL OR TRIM(p_email) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: email is required';
    END IF;
    IF p_phone IS NULL OR TRIM(p_phone) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: phone is required';
    END IF;
    IF p_password_hash IS NULL OR TRIM(p_password_hash) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: password_hash is required';
    END IF;

    SELECT role_id INTO v_customer_role_id
    FROM ROLE
    WHERE role_name = 'CUSTOMER'
    LIMIT 1;

    IF v_customer_role_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'STATE: CUSTOMER role not found';
    END IF;

    START TRANSACTION;
        INSERT INTO APP_USER (full_name, email, phone, password_hash)
        VALUES (TRIM(p_full_name), TRIM(p_email), TRIM(p_phone), p_password_hash);

        SET p_user_id = LAST_INSERT_ID();

        INSERT INTO USER_ROLE (user_id, role_id)
        VALUES (p_user_id, v_customer_role_id);
    COMMIT;
END$$

-- 2) sp_open_account (FR2)
-- Mục đích: Mở tài khoản ngân hàng mới với số dư ban đầu 0 và trạng thái ACTIVE.
-- Tham số:
--   p_actor_id           : ID người thực hiện
--   p_user_id            : ID chủ tài khoản
--   p_currency_code      : Mã tiền tệ (CHAR(3))
--   p_account_type       : Loại tài khoản ('CHECKING' hoặc 'SAVINGS')
--   OUT p_account_number : Số tài khoản mới được sinh
-- Quyền cần có: ('ACCOUNT', 'OPEN')
DROP PROCEDURE IF EXISTS sp_open_account$$
CREATE PROCEDURE sp_open_account(
    IN  p_actor_id       INT,
    IN  p_user_id        INT,
    IN  p_currency_code  CHAR(3),
    IN  p_account_type   VARCHAR(10),
    OUT p_account_number VARCHAR(20)
)
BEGIN
    DECLARE v_next_acc VARCHAR(20);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- Kiểm tra quyền trước giao dịch
    IF fn_has_permission(p_actor_id, 'ACCOUNT', 'OPEN') = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'AUTH: permission denied';
    END IF;

    -- Kiểm tra đầu vào (không kiểm tra BR11 để UNIQUE (user_id, currency_code) tự báo lỗi)
    IF p_user_id IS NULL OR NOT EXISTS (SELECT 1 FROM APP_USER WHERE user_id = p_user_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: user not found';
    END IF;

    IF p_currency_code IS NULL OR NOT EXISTS (SELECT 1 FROM CURRENCY WHERE currency_code = p_currency_code) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: currency not found';
    END IF;

    IF p_account_type IS NULL OR p_account_type NOT IN ('CHECKING', 'SAVINGS') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: invalid account_type';
    END IF;

    START TRANSACTION;
        -- Lưu ý: nếu hai lệnh chạy cùng lúc tính trùng số tài khoản thì khóa chính PRIMARY sẽ từ chối một lệnh, chấp nhận được cho bài này.
        SELECT CAST(COALESCE(MAX(CAST(account_number AS UNSIGNED)), 1000000000) + 1 AS CHAR(20))
          INTO v_next_acc
        FROM ACCOUNT;

        INSERT INTO ACCOUNT (account_number, user_id, currency_code, account_type, balance, status)
        VALUES (v_next_acc, p_user_id, p_currency_code, p_account_type, 0, 'ACTIVE');

        SET p_account_number = v_next_acc;
    COMMIT;
END$$

-- 3) sp_set_account_status (FR2)
-- Mục đích: Thay đổi trạng thái tài khoản (ACTIVE, FROZEN, CLOSED).
-- Tham số:
--   p_actor_id       : ID người thực hiện
--   p_account_number : Số tài khoản cần đổi trạng thái
--   p_new_status     : Trạng thái mới ('ACTIVE', 'FROZEN', 'CLOSED')
-- Quyền cần có: ('ACCOUNT', 'FREEZE') cho 'FROZEN'/'ACTIVE'; ('ACCOUNT', 'CLOSE') cho 'CLOSED'
DROP PROCEDURE IF EXISTS sp_set_account_status$$
CREATE PROCEDURE sp_set_account_status(
    IN p_actor_id       INT,
    IN p_account_number VARCHAR(20),
    IN p_new_status     VARCHAR(10)
)
BEGIN
    DECLARE v_current_status VARCHAR(10) DEFAULT NULL;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_current_status = NULL;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- Kiểm tra trạng thái hợp lệ và quyền tương ứng trước giao dịch
    IF p_new_status IS NULL OR p_new_status NOT IN ('ACTIVE', 'FROZEN', 'CLOSED') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: invalid status';
    END IF;

    IF p_new_status IN ('FROZEN', 'ACTIVE') THEN
        IF fn_has_permission(p_actor_id, 'ACCOUNT', 'FREEZE') = 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'AUTH: permission denied';
        END IF;
    ELSE
        IF fn_has_permission(p_actor_id, 'ACCOUNT', 'CLOSE') = 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'AUTH: permission denied';
        END IF;
    END IF;

    IF p_account_number IS NULL OR TRIM(p_account_number) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: account not found';
    END IF;

    START TRANSACTION;
        SELECT status INTO v_current_status
        FROM ACCOUNT
        WHERE account_number = p_account_number
        FOR UPDATE;

        IF v_current_status IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: account not found';
        END IF;

        IF v_current_status = 'CLOSED' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'STATE: a CLOSED account cannot change status';
        END IF;

        IF v_current_status = p_new_status THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'STATE: account already has this status';
        END IF;

        -- Không tự kiểm tra số dư khi đóng: để trigger BR12 (trg_account_before_update_close) tự chặn
        UPDATE ACCOUNT
        SET status = p_new_status
        WHERE account_number = p_account_number;
    COMMIT;
END$$

-- 4) sp_assign_role (FR6)
-- Mục đích: Gán vai trò cho người dùng.
-- Tham số:
--   p_actor_id : ID người thực hiện
--   p_user_id  : ID người dùng được gán vai trò
--   p_role_id  : ID vai trò được gán
-- Quyền cần có: ('ROLE', 'ASSIGN')
DROP PROCEDURE IF EXISTS sp_assign_role$$
CREATE PROCEDURE sp_assign_role(
    IN p_actor_id INT,
    IN p_user_id    INT,
    IN p_role_id    INT
)
BEGIN
    IF fn_has_permission(p_actor_id, 'ROLE', 'ASSIGN') = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'AUTH: permission denied';
    END IF;

    IF p_user_id IS NULL OR NOT EXISTS (SELECT 1 FROM APP_USER WHERE user_id = p_user_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: user not found';
    END IF;

    IF p_role_id IS NULL OR NOT EXISTS (SELECT 1 FROM ROLE WHERE role_id = p_role_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: role not found';
    END IF;

    IF EXISTS (SELECT 1 FROM USER_ROLE WHERE user_id = p_user_id AND role_id = p_role_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'STATE: role already assigned';
    END IF;

    INSERT INTO USER_ROLE (user_id, role_id)
    VALUES (p_user_id, p_role_id);
END$$

DELIMITER ;
