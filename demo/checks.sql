-- CÁCH CHẠY:
--   mysql -u root -p --force --table < demo/day1_checks.sql
-- Lưu ý: Phải dùng tùy chọn --force để các lệnh cố tình vi phạm ở Phần A không làm dừng cả file.

USE bank_db;

-- ============================================================================
-- PHẦN A: 12 LỆNH SAI PHẢI BỊ TỪ CHỐI (bọc trong TRANSACTION + ROLLBACK)
-- ============================================================================
START TRANSACTION;

-- 1. BR1: Số dư tài khoản không âm (balance = -1)
-- KẾT QUẢ MONG ĐỢI: bị từ chối (CHECK constraint 'chk_account_balance_nonneg' violated; chưa chạy thực tế để ghi mã lỗi)
INSERT INTO ACCOUNT (account_number, user_id, currency_code, account_type, balance, status)
VALUES ('9000000001', 4, 'VND', 'CHECKING', -1, 'ACTIVE');

-- 2. BR2: Số tiền giao dịch phải > 0 (amount = 0)
-- KẾT QUẢ MONG ĐỢI: bị từ chối (CHECK constraint 'chk_transfer_amount_pos' violated; chưa chạy thực tế để ghi mã lỗi)
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
VALUES ('1000000001', '1000000003', 0, 'PENDING', 'Test BR2 amount = 0', 'k-amount-0');

-- 3. BR3: Tài khoản nguồn phải khác tài khoản đích
-- KẾT QUẢ MONG ĐỢI: bị từ chối (CHECK constraint 'chk_transfer_diff_accounts' violated; chưa chạy thực tế để ghi mã lỗi)
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
VALUES ('1000000001', '1000000001', 100, 'PENDING', 'Test BR3 same account', 'k-same');

-- 4a. BR6 (bước chuẩn bị): Chèn một TRANSFER hợp lệ với idempotency_key = 'k-dup'
-- KẾT QUẢ MONG ĐỢI: PHẢI THÀNH CÔNG
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
VALUES ('1000000001', '1000000003', 1000, 'PENDING', 'Test BR6 valid first insert', 'k-dup');

-- 4b. BR6: Chèn lần hai cùng idempotency_key = 'k-dup'
-- KẾT QUẢ MONG ĐỢI: bị từ chối (Duplicate entry cho uq_transfer_idempotency_key; chưa chạy thực tế để ghi mã lỗi)
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
VALUES ('1000000001', '1000000003', 2000, 'PENDING', 'Test BR6 duplicate key', 'k-dup');

-- 5. BR10: Trùng email người dùng ('an.nguyen@example.com')
-- KẾT QUẢ MONG ĐỢI: bị từ chối (Duplicate entry cho uq_app_user_email; chưa chạy thực tế để ghi mã lỗi)
INSERT INTO APP_USER (full_name, email, phone, password_hash)
VALUES ('Test Trung Email', 'an.nguyen@example.com', '0999000001', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456');

-- 6. BR10: Trùng số điện thoại ('0901000001')
-- KẾT QUẢ MONG ĐỢI: bị từ chối (Duplicate entry cho uq_app_user_phone; chưa chạy thực tế để ghi mã lỗi)
INSERT INTO APP_USER (full_name, email, phone, password_hash)
VALUES ('Test Trung Phone', 'new.phone.test@example.com', '0901000001', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456');

-- 7. BR11: Mỗi người dùng tối đa 1 tài khoản cho mỗi loại tiền (user 1 đã có VND)
-- KẾT QUẢ MONG ĐỢI: bị từ chối (Duplicate entry cho uq_account_user_currency; chưa chạy thực tế để ghi mã lỗi)
INSERT INTO ACCOUNT (account_number, user_id, currency_code, account_type, balance, status)
VALUES ('9000000002', 1, 'VND', 'SAVINGS', 0, 'ACTIVE');

-- 8. BR8: Công thức số dư BALANCE_HISTORY sai (DEPOSIT 100 nhưng balance_after = balance_before)
-- KẾT QUẢ MONG ĐỢI: bị từ chối (CHECK constraint 'chk_bh_balance_math' violated; chưa chạy thực tế để ghi mã lỗi)
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, transfer_id)
VALUES ('1000000001', 2, 'DEPOSIT', 100, 50000000, 50000000, NULL);

-- 9. Ràng buộc liên kết giao dịch: DEBIT nhưng transfer_id IS NULL (BR8 đúng)
-- KẾT QUẢ MONG ĐỢI: bị từ chối (CHECK constraint 'chk_bh_transfer_link' violated; chưa chạy thực tế để ghi mã lỗi)
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, transfer_id)
VALUES ('1000000001', 2, 'DEBIT', 100, 50000000, 49999900, NULL);

-- 10. Trạng thái tài khoản không hợp lệ (status = 'LOCKED', ngoài ACTIVE/FROZEN/CLOSED)
-- KẾT QUẢ MONG ĐỢI: bị từ chối (CHECK constraint 'chk_account_status' violated; chưa chạy thực tế để ghi mã lỗi)
INSERT INTO ACCOUNT (account_number, user_id, currency_code, account_type, balance, status)
VALUES ('9000000003', 4, 'VND', 'CHECKING', 0, 'LOCKED');

-- 11. Khóa ngoại: user_id = 999 không tồn tại trong APP_USER
-- KẾT QUẢ MONG ĐỢI: bị từ chối (Foreign key constraint 'fk_account_user' fails; chưa chạy thực tế để ghi mã lỗi)
INSERT INTO ACCOUNT (account_number, user_id, currency_code, account_type, balance, status)
VALUES ('9000000004', 999, 'VND', 'CHECKING', 0, 'ACTIVE');

-- 12. Khóa ngoại: currency_code = 'EUR' không tồn tại trong CURRENCY
-- KẾT QUẢ MONG ĐỢI: bị từ chối (Foreign key constraint 'fk_account_currency' fails; chưa chạy thực tế để ghi mã lỗi)
INSERT INTO ACCOUNT (account_number, user_id, currency_code, account_type, balance, status)
VALUES ('9000000005', 4, 'EUR', 'CHECKING', 0, 'ACTIVE');

ROLLBACK;

-- ============================================================================
-- PHẦN B: TRUY VẤN KIỂM TRA TỔNG QUÁT
-- ============================================================================

-- a. Đếm số bảng trong bank_db (KẾT QUẢ MONG ĐỢI: 9)
SELECT COUNT(*) AS total_tables
FROM information_schema.tables
WHERE table_schema = 'bank_db';

-- b. Kiểm tra số dòng từng bảng
-- KẾT QUẢ MONG ĐỢI:
--   CURRENCY=2, ROLE=4, PERMISSION=14, ROLE_PERMISSION=19,
--   APP_USER=6, USER_ROLE=6, ACCOUNT=6, BALANCE_HISTORY=5, TRANSFER=0
SELECT 'CURRENCY' AS table_name, COUNT(*) AS row_count FROM CURRENCY
UNION ALL
SELECT 'ROLE', COUNT(*) FROM ROLE
UNION ALL
SELECT 'PERMISSION', COUNT(*) FROM PERMISSION
UNION ALL
SELECT 'ROLE_PERMISSION', COUNT(*) FROM ROLE_PERMISSION
UNION ALL
SELECT 'APP_USER', COUNT(*) FROM APP_USER
UNION ALL
SELECT 'USER_ROLE', COUNT(*) FROM USER_ROLE
UNION ALL
SELECT 'ACCOUNT', COUNT(*) FROM ACCOUNT
UNION ALL
SELECT 'BALANCE_HISTORY', COUNT(*) FROM BALANCE_HISTORY
UNION ALL
SELECT 'TRANSFER', COUNT(*) FROM TRANSFER;

-- c. Đối soát BR8: số dư ACCOUNT phải khớp balance_after của dòng mới nhất trong BALANCE_HISTORY
-- KẾT QUẢ MONG ĐỢI: RỖNG (0 dòng)
SELECT a.account_number, a.balance
FROM ACCOUNT a
WHERE a.balance <> COALESCE(
    (SELECT h.balance_after
     FROM BALANCE_HISTORY h
     WHERE h.account_number = a.account_number
     ORDER BY h.entry_no DESC
     LIMIT 1),
    0
);

-- d. Kiểm tra chỉ mục (KẾT QUẢ MONG ĐỢI: có idx_bh_account_changed, idx_transfer_from_created, idx_transfer_to_created)
SHOW INDEX FROM BALANCE_HISTORY;
SHOW INDEX FROM TRANSFER;

-- e. Đếm số ràng buộc CHECK trong bank_db
-- KẾT QUẢ MONG ĐỢI: 11 (3 trên ACCOUNT, 3 trên TRANSFER, 5 trên BALANCE_HISTORY; chưa chạy thực tế để xác nhận)
SELECT COUNT(*) AS total_check_constraints
FROM information_schema.table_constraints
WHERE table_schema = 'bank_db' AND constraint_type = 'CHECK';
