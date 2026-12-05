-- Thứ tự chạy: chạy sau 01_schema.sql và 06_seed.sql
-- (vì 06_seed.sql có chèn dòng lịch sử khởi tạo cho tài khoản FROZEN mà trigger BR4 sẽ chặn nếu cài trước).
--
-- Bảng tóm tắt trigger:
--   trg_bh_before_insert_active      -> BR4       -> BALANCE_HISTORY
--   trg_transfer_before_insert       -> BR4, BR5  -> TRANSFER
--   trg_bh_no_update                 -> BR7       -> BALANCE_HISTORY
--   trg_bh_no_delete                 -> BR7       -> BALANCE_HISTORY
--   trg_transfer_no_update_success   -> BR9       -> TRANSFER
--   trg_transfer_no_delete_success   -> BR9       -> TRANSFER
--   trg_account_before_update_close  -> BR12      -> ACCOUNT

USE bank_db;

DELIMITER $$

-- BR4: Chỉ tài khoản ACTIVE mới được ghi nhận biến động số dư (gửi, nhận, nạp, rút)
DROP TRIGGER IF EXISTS trg_bh_before_insert_active$$
CREATE TRIGGER trg_bh_before_insert_active
BEFORE INSERT ON BALANCE_HISTORY
FOR EACH ROW
BEGIN
    DECLARE v_status VARCHAR(10) DEFAULT NULL;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_status = NULL;

    SELECT status INTO v_status
    FROM ACCOUNT
    WHERE account_number = NEW.account_number;

    IF v_status IS NOT NULL AND v_status <> 'ACTIVE' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'BR4: account is not ACTIVE';
    END IF;
END$$

-- BR4 + BR5: Kiểm tra trạng thái ACTIVE và cùng loại tiền khi tạo giao dịch chuyển tiền
-- Lưu ý: Chỉ áp dụng khi NEW.status <> 'FAILED' (dòng FAILED chỉ ghi lại một lần thử bị từ chối, không di chuyển tiền).
DROP TRIGGER IF EXISTS trg_transfer_before_insert$$
CREATE TRIGGER trg_transfer_before_insert
BEFORE INSERT ON TRANSFER
FOR EACH ROW
BEGIN
    DECLARE v_from_status   VARCHAR(10) DEFAULT NULL;
    DECLARE v_from_currency CHAR(3)     DEFAULT NULL;
    DECLARE v_to_status     VARCHAR(10) DEFAULT NULL;
    DECLARE v_to_currency   CHAR(3)     DEFAULT NULL;
    DECLARE CONTINUE HANDLER FOR NOT FOUND BEGIN END;

    IF NEW.status <> 'FAILED' THEN
        SELECT status, currency_code
          INTO v_from_status, v_from_currency
        FROM ACCOUNT
        WHERE account_number = NEW.from_account;

        SELECT status, currency_code
          INTO v_to_status, v_to_currency
        FROM ACCOUNT
        WHERE account_number = NEW.to_account;

        -- Kiểm tra BR4 trước BR5
        IF (v_from_status IS NOT NULL AND v_from_status <> 'ACTIVE')
           OR (v_to_status IS NOT NULL AND v_to_status <> 'ACTIVE') THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'BR4: account is not ACTIVE';
        END IF;

        IF v_from_currency IS NOT NULL
           AND v_to_currency IS NOT NULL
           AND v_from_currency <> v_to_currency THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'BR5: accounts must use the same currency';
        END IF;
    END IF;
END$$

-- BR7: Lịch sử biến động số dư chỉ thêm mới, không được sửa
DROP TRIGGER IF EXISTS trg_bh_no_update$$
CREATE TRIGGER trg_bh_no_update
BEFORE UPDATE ON BALANCE_HISTORY
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'BR7: balance history is append-only';
END$$

-- BR7: Lịch sử biến động số dư chỉ thêm mới, không được xóa
DROP TRIGGER IF EXISTS trg_bh_no_delete$$
CREATE TRIGGER trg_bh_no_delete
BEFORE DELETE ON BALANCE_HISTORY
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'BR7: balance history is append-only';
END$$

-- BR9: Giao dịch đã SUCCESS không được sửa (cho phép PENDING -> SUCCESS và PENDING -> FAILED)
DROP TRIGGER IF EXISTS trg_transfer_no_update_success$$
CREATE TRIGGER trg_transfer_no_update_success
BEFORE UPDATE ON TRANSFER
FOR EACH ROW
BEGIN
    IF OLD.status = 'SUCCESS' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'BR9: a SUCCESS transfer cannot be modified; create a new transfer to refund';
    END IF;
END$$

-- BR9: Giao dịch đã SUCCESS không được xóa
DROP TRIGGER IF EXISTS trg_transfer_no_delete_success$$
CREATE TRIGGER trg_transfer_no_delete_success
BEFORE DELETE ON TRANSFER
FOR EACH ROW
BEGIN
    IF OLD.status = 'SUCCESS' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'BR9: a SUCCESS transfer cannot be deleted';
    END IF;
END$$

-- BR12: Chỉ được đóng tài khoản (CLOSED) khi số dư bằng 0
DROP TRIGGER IF EXISTS trg_account_before_update_close$$
CREATE TRIGGER trg_account_before_update_close
BEFORE UPDATE ON ACCOUNT
FOR EACH ROW
BEGIN
    IF NEW.status = 'CLOSED' AND OLD.status <> 'CLOSED' AND NEW.balance <> 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'BR12: account balance must be 0 to close';
    END IF;
END$$

DELIMITER ;
