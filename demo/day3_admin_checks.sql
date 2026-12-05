-- CÁCH CHẠY:
--   mysql -u root -p --force --table
--   Trong dấu nhắc mysql>, chạy trên CSDL vừa nạp mới theo đúng thứ tự:
--     source sql/01_schema.sql
--     source sql/06_seed.sql
--     source sql/02_functions.sql
--     source sql/02_triggers.sql
--     source sql/03_procedures_admin.sql
--     source demo/day3_admin_checks.sql
-- LƯU Ý: File này gọi các thủ tục có START TRANSACTION/COMMIT bên trong nên KHÔNG bọc trong
-- START TRANSACTION ... ROLLBACK ngoài và sẽ làm thay đổi dữ liệu thật.
-- Nếu muốn chạy lại file này, phải nạp lại từ sql/01_schema.sql.

USE bank_db;

-- ============================================================================
-- PHẦN A: KIỂM TRA sp_register_user
-- ============================================================================

-- 1. sp_register_user: ADMIN (user 6) đăng ký người dùng mới hợp lệ
-- KẾT QUẢ MONG ĐỢI: thành công, @u1 = 7 và người dùng mới có đúng vai trò CUSTOMER
CALL sp_register_user(6, 'Test User One', 't1@example.com', '0905000001', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456', @u1);
SELECT @u1 AS new_user_id;
SELECT ur.user_id, r.role_id, r.role_name
FROM USER_ROLE ur
INNER JOIN ROLE r ON ur.role_id = r.role_id
WHERE ur.user_id = @u1;

-- 2. sp_register_user: CUSTOMER (user 1) gọi đăng ký người dùng khác
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'AUTH: permission denied'
CALL sp_register_user(1, 'Test User Two', 't2@example.com', '0905000002', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456', @u_err);

-- 3. sp_register_user: TELLER (user 4) gọi đăng ký người dùng
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'AUTH: permission denied'
CALL sp_register_user(4, 'Test User Two', 't2@example.com', '0905000002', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456', @u_err);

-- 4. sp_register_user: ADMIN (user 6) truyền full_name rỗng
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'INPUT: full_name is required'
CALL sp_register_user(6, '', 't2@example.com', '0905000002', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456', @u_err);

-- 5. sp_register_user: ADMIN (user 6) truyền email trùng 'an.nguyen@example.com' (phone mới '0905000002')
-- KẾT QUẢ MONG ĐỢI: bị từ chối lỗi trùng khóa 1062 (BR10); sau lệnh này số dòng có phone '0905000002' = 0
CALL sp_register_user(6, 'Test Dup Email', 'an.nguyen@example.com', '0905000002', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456', @u_err);
SELECT COUNT(*) AS orphan_user_count FROM APP_USER WHERE phone = '0905000002';

-- ============================================================================
-- PHẦN B: KIỂM TRA sp_open_account
-- ============================================================================

-- 6. sp_open_account: TELLER (user 4) mở tài khoản VND CHECKING cho @u1
-- KẾT QUẢ MONG ĐỢI: thành công, @acc1 = '1000000007', balance = 0, status = 'ACTIVE'
CALL sp_open_account(4, @u1, 'VND', 'CHECKING', @acc1);
SELECT @acc1 AS opened_acc1;
SELECT account_number, user_id, currency_code, account_type, balance, status
FROM ACCOUNT
WHERE account_number = @acc1;

-- 7. sp_open_account: CUSTOMER (user 1) gọi mở tài khoản
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'AUTH: permission denied'
CALL sp_open_account(1, @u1, 'USD', 'CHECKING', @acc_err);

-- 8. sp_open_account: TELLER (user 4) mở thêm tài khoản VND cho @u1 (đã có VND)
-- KẾT QUẢ MONG ĐỢI: bị từ chối lỗi trùng khóa 1062 (BR11: uq_account_user_currency)
CALL sp_open_account(4, @u1, 'VND', 'SAVINGS', @acc_err);

-- 9. sp_open_account: TELLER (user 4) mở tài khoản USD SAVINGS cho @u1
-- KẾT QUẢ MONG ĐỢI: thành công, @acc2 = '1000000008'
CALL sp_open_account(4, @u1, 'USD', 'SAVINGS', @acc2);
SELECT @acc2 AS opened_acc2;

-- 10. sp_open_account: TELLER (user 4) truyền account_type = 'FIXED'
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'INPUT: invalid account_type'
CALL sp_open_account(4, 4, 'VND', 'FIXED', @acc_err);

-- 11. sp_open_account: TELLER (user 4) truyền user_id = 999 không tồn tại
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'INPUT: user not found'
CALL sp_open_account(4, 999, 'VND', 'CHECKING', @acc_err);

-- 12. sp_open_account: TELLER (user 4) truyền currency_code = 'EUR' không tồn tại
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'INPUT: currency not found'
CALL sp_open_account(4, 4, 'EUR', 'CHECKING', @acc_err);

-- ============================================================================
-- PHẦN C: KIỂM TRA sp_set_account_status
-- ============================================================================

-- 13. sp_set_account_status: ADMIN (user 6) đóng băng @acc1
-- KẾT QUẢ MONG ĐỢI: thành công, status của @acc1 = 'FROZEN'
CALL sp_set_account_status(6, @acc1, 'FROZEN');
SELECT account_number, status FROM ACCOUNT WHERE account_number = @acc1;

-- 14. sp_set_account_status: TELLER (user 4) đóng băng @acc2
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'AUTH: permission denied'
CALL sp_set_account_status(4, @acc2, 'FROZEN');

-- 15. sp_set_account_status: ADMIN (user 6) đặt @acc1 = 'FROZEN' lần nữa
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'STATE: account already has this status'
CALL sp_set_account_status(6, @acc1, 'FROZEN');

-- 16. sp_set_account_status: ADMIN (user 6) mở lại @acc1 = 'ACTIVE'
-- KẾT QUẢ MONG ĐỢI: thành công, status của @acc1 = 'ACTIVE'
CALL sp_set_account_status(6, @acc1, 'ACTIVE');
SELECT account_number, status FROM ACCOUNT WHERE account_number = @acc1;

-- 17. sp_set_account_status: ADMIN (user 6) đóng tài khoản '1000000001' còn số dư 50.000.000
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'BR12: account balance must be 0 to close' (do trigger chặn); status vẫn ACTIVE
CALL sp_set_account_status(6, '1000000001', 'CLOSED');
SELECT account_number, balance, status FROM ACCOUNT WHERE account_number = '1000000001';

-- 18. sp_set_account_status: ADMIN (user 6) đóng @acc2 (số dư 0)
-- KẾT QUẢ MONG ĐỢI: thành công, status của @acc2 = 'CLOSED'
CALL sp_set_account_status(6, @acc2, 'CLOSED');
SELECT account_number, status FROM ACCOUNT WHERE account_number = @acc2;

-- 19. sp_set_account_status: ADMIN (user 6) mở lại @acc2 đã CLOSED
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'STATE: a CLOSED account cannot change status'
CALL sp_set_account_status(6, @acc2, 'ACTIVE');

-- 20. sp_set_account_status: ADMIN (user 6) truyền trạng thái 'LOCKED' không hợp lệ
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'INPUT: invalid status'
CALL sp_set_account_status(6, @acc1, 'LOCKED');

-- 21. sp_set_account_status: ADMIN (user 6) truyền tài khoản '9999999999' không tồn tại
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'INPUT: account not found'
CALL sp_set_account_status(6, '9999999999', 'FROZEN');

-- ============================================================================
-- PHẦN D: KIỂM TRA sp_assign_role
-- ============================================================================

-- 22. sp_assign_role: ADMIN (user 6) gán thêm vai trò 2 (TELLER) cho @u1
-- KẾT QUẢ MONG ĐỢI: thành công, số vai trò của @u1 = 2
CALL sp_assign_role(6, @u1, 2);
SELECT COUNT(*) AS user_role_count FROM USER_ROLE WHERE user_id = @u1;

-- 23. sp_assign_role: ADMIN (user 6) gán lại vai trò 2 cho @u1
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'STATE: role already assigned'
CALL sp_assign_role(6, @u1, 2);

-- 24. sp_assign_role: CUSTOMER (user 1) gọi gán vai trò
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'AUTH: permission denied'
CALL sp_assign_role(1, @u1, 3);

-- 25a. sp_assign_role: ADMIN (user 6) truyền role_id = 99 không tồn tại
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'INPUT: role not found'
CALL sp_assign_role(6, @u1, 99);

-- 25b. sp_assign_role: ADMIN (user 6) truyền user_id = 999 không tồn tại
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo 'INPUT: user not found'
CALL sp_assign_role(6, 999, 2);

-- ============================================================================
-- PHẦN E: TRUY VẤN TỔNG KẾT
-- ============================================================================

-- a. Số dòng hiện tại của các bảng liên quan
-- KẾT QUẢ MONG ĐỢI: APP_USER = 7, ACCOUNT = 8, USER_ROLE = 8, TRANSFER = 0
SELECT 'APP_USER' AS table_name, COUNT(*) AS row_count FROM APP_USER
UNION ALL
SELECT 'ACCOUNT', COUNT(*) FROM ACCOUNT
UNION ALL
SELECT 'USER_ROLE', COUNT(*) FROM USER_ROLE
UNION ALL
SELECT 'TRANSFER', COUNT(*) FROM TRANSFER;

-- b. Danh sách 8 tài khoản
-- KẾT QUẢ MONG ĐỢI: 8 dòng; '1000000007' ACTIVE, '1000000008' CLOSED, '1000000001' vẫn ACTIVE
SELECT account_number, user_id, currency_code, balance, status
FROM ACCOUNT
ORDER BY account_number;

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

-- d. Số thủ tục lưu trữ trong bank_db (KẾT QUẢ MONG ĐỢI: 4)
SELECT COUNT(*) AS total_procedures
FROM information_schema.routines
WHERE routine_schema = 'bank_db'
  AND routine_type = 'PROCEDURE';
