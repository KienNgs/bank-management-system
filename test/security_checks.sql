-- KIỂM TRA PHÂN QUYỀN CƠ SỞ DỮ LIỆU
-- Chạy sau khi nạp mới đủ thứ tự: 01_schema, 06_seed, 02_functions, 02_triggers, 03_procedures_admin,
-- 03_procedures_money, 03_procedures_transfer, 04_reports, 05_security.
-- Mỗi phần dùng một tài khoản đăng nhập riêng (mật khẩu demo nằm trong sql/05_security.sql):
--   Phần A: mysql -u root -p --force --table < (phần A)
--   Phần B: mysql -u app_customer -p --force --table
--   Phần C: mysql -u app_teller -p --force --table
--   Phần D: mysql -u app_auditor -p --force --table
--   Phần E: mysql -u app_admin -p --force --table
-- Trong từng phiên, chạy phần tương ứng bên dưới (sao chép các lệnh hoặc dùng source rồi bỏ qua phần không thuộc tài khoản).
-- Lưu ý: các lệnh bị từ chối ở tầng quyền MySQL (mã 1142 cho bảng, 1370 cho thủ tục); việc actor_id có quyền
-- nghiệp vụ hay không do fn_has_permission kiểm tra bên trong thủ tục (đã kiểm tra ở các file kiểm tra thủ tục).
-- Chạy lại file này phải nạp lại từ sql/01_schema.sql.

USE bank_db;

-- ============================================================================
-- PHẦN A (root): KIỂM TRA QUYỀN ĐƯỢC CẤP
-- ============================================================================

-- A1. KẾT QUẢ MONG ĐỢI: chỉ thấy EXECUTE trên sp_transfer, sp_account_statement, sp_search_transfers; không có quyền trên bảng
SHOW GRANTS FOR 'app_customer'@'localhost' USING 'role_customer';
-- A2. KẾT QUẢ MONG ĐỢI: chỉ thấy EXECUTE trên sp_open_account, sp_deposit, sp_withdraw, sp_account_statement, sp_search_transfers
SHOW GRANTS FOR 'app_teller'@'localhost' USING 'role_teller';
-- A3. KẾT QUẢ MONG ĐỢI: EXECUTE trên sp_account_statement, sp_search_transfers và SELECT trên view v_balance_mismatch; không có quyền ghi
SHOW GRANTS FOR 'app_auditor'@'localhost' USING 'role_auditor';
-- A4. KẾT QUẢ MONG ĐỢI: chỉ thấy EXECUTE trên sp_register_user, sp_open_account, sp_set_account_status, sp_assign_role
SHOW GRANTS FOR 'app_admin'@'localhost' USING 'role_admin';

-- ============================================================================
-- PHẦN B (app_customer)
-- ============================================================================

-- B1. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1142, SELECT command denied)
SELECT * FROM bank_db.ACCOUNT;
-- B2. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1142, INSERT command denied)
INSERT INTO bank_db.ACCOUNT (account_number, user_id, currency_code, account_type, balance, status)
VALUES ('9000000001', 4, 'VND', 'CHECKING', 0, 'ACTIVE');
-- B3. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1142, UPDATE command denied)
UPDATE bank_db.ACCOUNT SET balance = 1;
-- B4. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1142, DELETE command denied)
DELETE FROM bank_db.BALANCE_HISTORY;
-- B5. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1370, execute command denied)
CALL bank_db.sp_deposit(4, '1000000001', 500, @e, @b);
-- B6. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1370, execute command denied)
CALL bank_db.sp_set_account_status(6, '1000000004', 'FROZEN');
-- B7. KẾT QUẢ MONG ĐỢI: thành công, @s = SUCCESS
CALL bank_db.sp_transfer(1, '1000000001', '1000000003', 1000, 'sec', 'sec-1', @t, @s);
SELECT @s AS transfer_status;

-- ============================================================================
-- PHẦN C (app_teller)
-- ============================================================================

-- C1. KẾT QUẢ MONG ĐỢI: thành công
CALL bank_db.sp_deposit(4, '1000000001', 500, @e, @b);
SELECT @e AS entry_no, @b AS balance_after;
-- C2. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1370, execute command denied)
CALL bank_db.sp_transfer(1, '1000000001', '1000000003', 1000, 'sec', 'sec-2', @t, @s);
-- C3. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1370, execute command denied)
CALL bank_db.sp_register_user(6, 'Sec Test', 'sec@example.com', '0906000001', 'hash', @u);
-- C4. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1142, SELECT command denied)
SELECT * FROM bank_db.ACCOUNT;

-- ============================================================================
-- PHẦN D (app_auditor)
-- ============================================================================

-- D1. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1370)
CALL bank_db.sp_deposit(4, '1000000001', 500, @e, @b);
-- D2. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1370)
CALL bank_db.sp_withdraw(4, '1000000001', 500, @e, @b);
-- D3. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1370)
CALL bank_db.sp_transfer(1, '1000000001', '1000000003', 1000, 'sec', 'sec-3', @t, @s);
-- D4. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1370)
CALL bank_db.sp_open_account(4, 1, 'VND', 'CHECKING', @a);
-- D5. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1142, SELECT command denied)
SELECT * FROM bank_db.ACCOUNT;
-- D6. KẾT QUẢ MONG ĐỢI: thành công, trả về sao kê tài khoản '1000000001'
CALL bank_db.sp_account_statement(5, '1000000001', NULL, NULL);
-- D7. KẾT QUẢ MONG ĐỢI: chạy được, kết quả rỗng (0 dòng)
SELECT * FROM bank_db.v_balance_mismatch;

-- ============================================================================
-- PHẦN E (app_admin)
-- ============================================================================

-- E1. KẾT QUẢ MONG ĐỢI: thành công
CALL bank_db.sp_set_account_status(6, '1000000004', 'FROZEN');
-- E2. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1370)
CALL bank_db.sp_deposit(4, '1000000001', 500, @e, @b);
-- E3. KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1370)
CALL bank_db.sp_transfer(1, '1000000001', '1000000003', 1000, 'sec', 'sec-4', @t, @s);
