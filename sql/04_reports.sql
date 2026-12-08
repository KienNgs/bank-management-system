-- Thứ tự chạy: chạy sau 01_schema.sql, 06_seed.sql, 02_functions.sql, 02_triggers.sql,
-- 03_procedures_admin.sql, 03_procedures_money.sql và 03_procedures_transfer.sql.
-- Các thủ tục báo cáo, tra cứu giao dịch và view đối soát số dư (FR7, BR8).

USE bank_db;

DELIMITER $$

-- 1) sp_account_statement (FR7)
-- Mục đích: Xuất sao kê biến động số dư của một tài khoản trong khoảng thời gian tùy chọn.
-- Tham số:
--   p_actor_id       : ID người thực hiện
--   p_account_number : Số tài khoản cần xem sao kê
--   p_from           : Thời điểm bắt đầu (NULL = không giới hạn dưới)
--   p_to             : Thời điểm kết thúc (NULL = không giới hạn trên)
-- Quyền cần có: ('HISTORY', 'READ_ALL') hoặc ('HISTORY', 'READ_OWN') kèm sở hữu tài khoản
DROP PROCEDURE IF EXISTS sp_account_statement$$
CREATE PROCEDURE sp_account_statement(
    IN p_actor_id       INT,
    IN p_account_number VARCHAR(20),
    IN p_from           DATETIME,
    IN p_to             DATETIME
)
BEGIN
    DECLARE v_can_all TINYINT(1) DEFAULT 0;
    DECLARE v_can_own TINYINT(1) DEFAULT 0;

    -- (a) Kiểm tra quyền đọc lịch sử
    SET v_can_all = fn_has_permission(p_actor_id, 'HISTORY', 'READ_ALL');
    SET v_can_own = fn_has_permission(p_actor_id, 'HISTORY', 'READ_OWN');

    IF v_can_all = 0 AND v_can_own = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'AUTH: permission denied';
    END IF;

    -- (b) Kiểm tra tài khoản tồn tại
    IF p_account_number IS NULL
       OR NOT EXISTS (SELECT 1 FROM ACCOUNT WHERE account_number = p_account_number) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: account not found';
    END IF;

    -- (c) Nếu chỉ có READ_OWN thì phải là chủ sở hữu tài khoản
    IF v_can_all = 0 AND fn_owns_account(p_actor_id, p_account_number) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'AUTH: permission denied';
    END IF;

    -- (d) Kiểm tra khoảng thời gian hợp lệ
    IF p_from IS NOT NULL AND p_to IS NOT NULL AND p_from > p_to THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: invalid date range';
    END IF;

    SELECT entry_no,
           changed_at,
           entry_type,
           change_amount,
           balance_before,
           balance_after,
           transfer_id
    FROM BALANCE_HISTORY
    WHERE account_number = p_account_number
      AND (p_from IS NULL OR changed_at >= p_from)
      AND (p_to   IS NULL OR changed_at <= p_to)
    ORDER BY entry_no;
END$$

-- 2) sp_search_transfers (FR7)
-- Mục đích: Tra cứu và lọc danh sách giao dịch chuyển tiền theo trạng thái, loại tiền, số tiền, thời gian.
-- Tham số:
--   p_actor_id   : ID người thực hiện
--   p_status     : Trạng thái giao dịch ('PENDING', 'SUCCESS', 'FAILED' hoặc NULL)
--   p_currency   : Mã tiền tệ của tài khoản nguồn (CHAR(3) hoặc NULL)
--   p_min_amount : Số tiền tối thiểu (NULL = không giới hạn)
--   p_max_amount : Số tiền tối đa (NULL = không giới hạn)
--   p_from       : Thời điểm tạo từ (NULL = không giới hạn)
--   p_to         : Thời điểm tạo đến (NULL = không giới hạn)
-- Quyền cần có: ('TRANSFER', 'READ_ALL') xem tất cả; ('TRANSFER', 'READ_OWN') chỉ xem giao dịch liên quan
DROP PROCEDURE IF EXISTS sp_search_transfers$$
CREATE PROCEDURE sp_search_transfers(
    IN p_actor_id   INT,
    IN p_status     VARCHAR(10),
    IN p_currency   CHAR(3),
    IN p_min_amount BIGINT,
    IN p_max_amount BIGINT,
    IN p_from       DATETIME,
    IN p_to         DATETIME
)
BEGIN
    DECLARE v_can_all TINYINT(1) DEFAULT 0;
    DECLARE v_can_own TINYINT(1) DEFAULT 0;

    SET v_can_all = fn_has_permission(p_actor_id, 'TRANSFER', 'READ_ALL');
    SET v_can_own = fn_has_permission(p_actor_id, 'TRANSFER', 'READ_OWN');

    IF v_can_all = 0 AND v_can_own = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'AUTH: permission denied';
    END IF;

    IF p_status IS NOT NULL AND p_status NOT IN ('PENDING', 'SUCCESS', 'FAILED') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: invalid status';
    END IF;

    IF p_min_amount IS NOT NULL AND p_max_amount IS NOT NULL AND p_min_amount > p_max_amount THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: invalid amount range';
    END IF;

    IF p_from IS NOT NULL AND p_to IS NOT NULL AND p_from > p_to THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INPUT: invalid date range';
    END IF;

    SELECT t.transfer_id,
           t.from_account,
           t.to_account,
           t.amount,
           a_from.currency_code,
           t.status,
           t.description,
           t.idempotency_key,
           t.created_at
    FROM TRANSFER t
    INNER JOIN ACCOUNT a_from ON t.from_account = a_from.account_number
    INNER JOIN ACCOUNT a_to   ON t.to_account   = a_to.account_number
    WHERE (v_can_all = 1 OR a_from.user_id = p_actor_id OR a_to.user_id = p_actor_id)
      AND (p_status     IS NULL OR t.status = p_status)
      AND (p_currency   IS NULL OR a_from.currency_code = p_currency)
      AND (p_min_amount IS NULL OR t.amount >= p_min_amount)
      AND (p_max_amount IS NULL OR t.amount <= p_max_amount)
      AND (p_from       IS NULL OR t.created_at >= p_from)
      AND (p_to         IS NULL OR t.created_at <= p_to)
    ORDER BY t.transfer_id;
END$$

DELIMITER ;

-- 3) v_balance_mismatch (BR8)
-- Mục đích: Đối soát số dư ACCOUNT với balance_after của dòng lịch sử mới nhất (hoặc 0 nếu chưa có lịch sử).
-- Bình thường view trả về RỖNG; nếu có dòng xuất hiện tức dữ liệu số dư bị lệch.
DROP VIEW IF EXISTS v_balance_mismatch;
CREATE VIEW v_balance_mismatch AS
SELECT a.account_number,
       a.balance,
       COALESCE(
           (SELECT h.balance_after
            FROM BALANCE_HISTORY h
            WHERE h.account_number = a.account_number
            ORDER BY h.entry_no DESC
            LIMIT 1),
           0
       ) AS last_balance_after
FROM ACCOUNT a
WHERE a.balance <> COALESCE(
    (SELECT h.balance_after
     FROM BALANCE_HISTORY h
     WHERE h.account_number = a.account_number
     ORDER BY h.entry_no DESC
     LIMIT 1),
    0
);
