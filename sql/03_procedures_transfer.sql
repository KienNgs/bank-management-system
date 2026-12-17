-- Thứ tự chạy: sau 01_schema.sql, 06_seed.sql, 02_functions.sql và 02_triggers.sql.
-- Thủ tục chuyển tiền giữa hai tài khoản: sp_transfer (FR4, FR5; NFR2).

USE bank_db;

DELIMITER $$

-- sp_transfer
-- Mục đích: chuyển tiền nguyên tử giữa hai tài khoản cùng loại tiền. Trong MỘT giao dịch CSDL:
--   khóa hai tài khoản theo thứ tự account_number tăng dần (tránh bế tắc, NFR2), kiểm tra điều kiện,
--   ghi TRANSFER, trừ nguồn, cộng đích, ghi 2 dòng BALANCE_HISTORY (DEBIT nguồn, CREDIT đích),
--   rồi đổi trạng thái TRANSFER sang SUCCESS. Có lỗi thì hoàn tác toàn bộ.
-- Tham số:
--   p_actor_id        : người thực hiện (phải có quyền TRANSFER.CREATE và là chủ tài khoản nguồn)
--   p_from_account    : tài khoản nguồn
--   p_to_account      : tài khoản đích
--   p_amount          : số tiền (> 0, đơn vị nhỏ nhất)
--   p_description     : nội dung chuyển tiền, có thể NULL
--   p_idempotency_key : khóa chống gửi lặp (BR6)
--   OUT p_transfer_id : mã giao dịch
--   OUT p_status      : SUCCESS, hoặc FAILED nếu gửi lại một khóa đã từng bị từ chối
-- Hành vi đáng chú ý:
--   * Gửi lại cùng khóa và cùng tham số: không trừ tiền lần nữa, trả về giao dịch cũ.
--     Cùng khóa nhưng khác tham số: báo lỗi INPUT.
--   * Từ chối vì nghiệp vụ (tài khoản không ACTIVE, khác loại tiền, không đủ số dư): hoàn tác,
--     ghi một dòng TRANSFER trạng thái FAILED (giao dịch riêng, không đổi số dư) rồi báo lỗi STATE.
--     Muốn thử lại phải dùng khóa chống trùng lặp mới.
--   * Lỗi đầu vào (INPUT) và lỗi quyền (AUTH) không ghi dòng FAILED.
--   * Gặp bế tắc (lỗi 1213) hoặc trùng khóa do hai lệnh cùng khóa chạy đồng thời (lỗi 1062):
--     thử lại tối đa 3 lần.
DROP PROCEDURE IF EXISTS sp_transfer$$
CREATE PROCEDURE sp_transfer(
    IN  p_actor_id        INT,
    IN  p_from_account    VARCHAR(20),
    IN  p_to_account      VARCHAR(20),
    IN  p_amount          BIGINT,
    IN  p_description     VARCHAR(255),
    IN  p_idempotency_key VARCHAR(64),
    OUT p_transfer_id     BIGINT,
    OUT p_status          VARCHAR(10)
)
main: BEGIN
    DECLARE v_attempt     INT DEFAULT 0;
    DECLARE v_retry       TINYINT DEFAULT 0;
    DECLARE v_notfound    TINYINT DEFAULT 0;
    DECLARE v_first       VARCHAR(20);
    DECLARE v_second      VARCHAR(20);
    DECLARE v_lock        VARCHAR(20);
    DECLARE v_ex_id       BIGINT;
    DECLARE v_ex_status   VARCHAR(10);
    DECLARE v_ex_from     VARCHAR(20);
    DECLARE v_ex_to       VARCHAR(20);
    DECLARE v_ex_amount   BIGINT;
    DECLARE v_from_bal    BIGINT;
    DECLARE v_to_bal      BIGINT;
    DECLARE v_from_status VARCHAR(10);
    DECLARE v_to_status   VARCHAR(10);
    DECLARE v_from_cur    CHAR(3);
    DECLARE v_to_cur      CHAR(3);
    DECLARE v_from_entry  INT;
    DECLARE v_to_entry    INT;
    DECLARE v_transfer_id BIGINT;
    DECLARE v_fail_msg    VARCHAR(128);

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_notfound = 1;

    -- Kiểm tra quyền và đầu vào trước khi mở giao dịch
    IF fn_has_permission(p_actor_id, 'TRANSFER', 'CREATE') = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'AUTH: khong co quyen thuc hien';
    END IF;

    IF p_idempotency_key IS NULL OR TRIM(p_idempotency_key) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: bat buoc nhap idempotency key';
    END IF;

    IF p_from_account IS NULL OR TRIM(p_from_account) = ''
       OR p_to_account IS NULL OR TRIM(p_to_account) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: bat buoc nhap so tai khoan';
    END IF;

    IF p_amount IS NULL OR p_amount <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: so tien phai lon hon 0';
    END IF;

    IF p_from_account = p_to_account THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: tai khoan nguon va dich phai khac nhau';
    END IF;

    IF fn_owns_account(p_actor_id, p_from_account) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'AUTH: nguoi thuc hien khong so huu tai khoan nguon';
    END IF;

    retry_loop: LOOP
        SET v_attempt = v_attempt + 1;
        SET v_retry = 0;

        -- Chống gửi lặp (BR6): khóa đã có thì trả về giao dịch cũ, không trừ tiền lần nữa.
        SET v_ex_id = NULL;
        SELECT transfer_id, status, from_account, to_account, amount
          INTO v_ex_id, v_ex_status, v_ex_from, v_ex_to, v_ex_amount
          FROM TRANSFER
         WHERE idempotency_key = p_idempotency_key;

        IF v_ex_id IS NOT NULL THEN
            IF v_ex_from <> p_from_account OR v_ex_to <> p_to_account OR v_ex_amount <> p_amount THEN
                SIGNAL SQLSTATE '45000'
                    SET MESSAGE_TEXT = 'INPUT: idempotency key da duoc su dung voi tham so khac';
            END IF;
            SET p_transfer_id = v_ex_id;
            SET p_status = v_ex_status;
            LEAVE main;
        END IF;

        BEGIN
            -- Bế tắc (1213) hoặc trùng khóa chống lặp do hai lệnh chạy đồng thời (1062):
            -- hoàn tác rồi để vòng lặp thử lại.
            DECLARE EXIT HANDLER FOR 1213, 1062
            BEGIN
                ROLLBACK;
                SET v_retry = 1;
            END;
            -- Mọi lỗi khác: hoàn tác và báo nguyên lỗi gốc.
            DECLARE EXIT HANDLER FOR SQLEXCEPTION
            BEGIN
                ROLLBACK;
                RESIGNAL;
            END;

            START TRANSACTION;

            SET v_from_cur = NULL;
            SET v_to_cur = NULL;

            -- NFR2: luôn khóa tài khoản có số nhỏ hơn trước, nên A->B và B->A không chờ vòng tròn.
            IF p_from_account < p_to_account THEN
                SET v_first = p_from_account;
                SET v_second = p_to_account;
            ELSE
                SET v_first = p_to_account;
                SET v_second = p_from_account;
            END IF;

            SELECT account_number INTO v_lock FROM ACCOUNT WHERE account_number = v_first FOR UPDATE;
            SELECT account_number INTO v_lock FROM ACCOUNT WHERE account_number = v_second FOR UPDATE;

            -- Đọc số dư, trạng thái, loại tiền khi đã giữ khóa cả hai dòng
            SELECT balance, status, currency_code
              INTO v_from_bal, v_from_status, v_from_cur
              FROM ACCOUNT WHERE account_number = p_from_account FOR UPDATE;
            SELECT balance, status, currency_code
              INTO v_to_bal, v_to_status, v_to_cur
              FROM ACCOUNT WHERE account_number = p_to_account FOR UPDATE;

            IF v_from_cur IS NULL THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: khong tim thay tai khoan nguon';
            END IF;
            IF v_to_cur IS NULL THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: khong tim thay tai khoan dich';
            END IF;

            -- Từ chối vì nghiệp vụ (BR4, BR5, đủ số dư)
            SET v_fail_msg = NULL;
            IF v_from_status <> 'ACTIVE' THEN
                SET v_fail_msg = 'STATE: tai khoan nguon khong o trang thai ACTIVE';
            ELSEIF v_to_status <> 'ACTIVE' THEN
                SET v_fail_msg = 'STATE: tai khoan dich khong o trang thai ACTIVE';
            ELSEIF v_from_cur <> v_to_cur THEN
                SET v_fail_msg = 'STATE: hai tai khoan phai cung loai tien te';
            ELSEIF v_from_bal < p_amount THEN
                SET v_fail_msg = 'STATE: so du khong du';
            END IF;

            IF v_fail_msg IS NOT NULL THEN
                -- Hoàn tác, ghi lại lần thử bị từ chối bằng một giao dịch riêng, rồi báo lỗi.
                ROLLBACK;
                START TRANSACTION;
                INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
                VALUES (p_from_account, p_to_account, p_amount, 'FAILED', p_description, p_idempotency_key);
                COMMIT;
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_fail_msg;
            END IF;

            INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
            VALUES (p_from_account, p_to_account, p_amount, 'PENDING', p_description, p_idempotency_key);
            SET v_transfer_id = LAST_INSERT_ID();

            -- entry_no kế tiếp của từng tài khoản (an toàn vì đã khóa dòng ACCOUNT)
            SELECT COALESCE(MAX(entry_no), 0) + 1 INTO v_from_entry
              FROM BALANCE_HISTORY WHERE account_number = p_from_account;
            SELECT COALESCE(MAX(entry_no), 0) + 1 INTO v_to_entry
              FROM BALANCE_HISTORY WHERE account_number = p_to_account;

            -- FR5: một lần chuyển tiền sinh hai dòng lịch sử, cùng giao dịch với việc đổi số dư
            INSERT INTO BALANCE_HISTORY (
                account_number, entry_no, entry_type, change_amount,
                balance_before, balance_after, transfer_id
            ) VALUES (
                p_from_account, v_from_entry, 'DEBIT', p_amount,
                v_from_bal, v_from_bal - p_amount, v_transfer_id
            );
            INSERT INTO BALANCE_HISTORY (
                account_number, entry_no, entry_type, change_amount,
                balance_before, balance_after, transfer_id
            ) VALUES (
                p_to_account, v_to_entry, 'CREDIT', p_amount,
                v_to_bal, v_to_bal + p_amount, v_transfer_id
            );

            UPDATE ACCOUNT SET balance = v_from_bal - p_amount WHERE account_number = p_from_account;
            UPDATE ACCOUNT SET balance = v_to_bal + p_amount   WHERE account_number = p_to_account;

            UPDATE TRANSFER SET status = 'SUCCESS' WHERE transfer_id = v_transfer_id;

            COMMIT;

            SET p_transfer_id = v_transfer_id;
            SET p_status = 'SUCCESS';
        END;

        IF v_retry = 0 THEN
            LEAVE retry_loop;
        END IF;

        IF v_attempt >= 3 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'STATE: giao dich chua the hoan tat, vui long thu lai';
        END IF;
    END LOOP retry_loop;
END main$$

DELIMITER ;