-- CÁCH CHẠY:
--   mysql -u root -p --force --table
--   Trong dấu nhắc mysql>, chạy trên CSDL vừa nạp mới theo đúng thứ tự:
--     source sql/01_schema.sql
--     source sql/06_seed.sql
--     source sql/02_functions.sql
--     source sql/02_triggers.sql
--     source sql/03_procedures_admin.sql
--     source sql/03_procedures_money.sql
--     source sql/03_procedures_transfer.sql
--     source sql/04_reports.sql
--     source demo/report_checks.sql
-- LƯU Ý: File này gọi các thủ tục giao dịch tự COMMIT bên trong nên KHÔNG bọc transaction ngoài.
-- Nếu muốn chạy lại file này, phải nạp lại từ sql/01_schema.sql.

USE bank_db;

-- ============================================================================
-- CHUẨN BỊ DỮ LIỆU KIỂM TRA
-- ============================================================================

-- 0a. Chuyển tiền hợp lệ 1.000.000 VND từ '1000000001' sang '1000000003'
-- KẾT QUẢ MONG ĐỢI: thành công (SUCCESS)
CALL sp_transfer(1, '1000000001', '1000000003', 1000000, 'r1', 'r-1', @t, @s);

-- 0b. TELLER (user 4) nạp 5.000 VND vào '1000000003'
-- KẾT QUẢ MONG ĐỢI: thành công
CALL sp_deposit(4, '1000000003', 5000, @e, @b);

-- 0c. Chuyển quá số dư từ '1000000001' sang '1000000003'
-- KẾT QUẢ MONG ĐỢI: bị từ chối với 'STATE: insufficient funds' và ghi lại 1 dòng TRANSFER trạng thái FAILED
CALL sp_transfer(1, '1000000001', '1000000003', 999999999999, 'r2', 'r-2', @t, @s);

-- ============================================================================
-- PHẦN A–C: KIỂM TRA sp_account_statement
-- ============================================================================

-- 1a. CUSTOMER (user 1) xem sao kê tài khoản của mình ('1000000001') -> KẾT QUẢ MONG ĐỢI: thành công, 2 dòng
CALL sp_account_statement(1, '1000000001', NULL, NULL);

-- 2a. TELLER (user 4) xem sao kê '1000000001' -> KẾT QUẢ MONG ĐỢI: thành công, 2 dòng
CALL sp_account_statement(4, '1000000001', NULL, NULL);

-- 3a. AUDITOR (user 5) xem sao kê '1000000001' -> KẾT QUẢ MONG ĐỢI: thành công, 2 dòng
CALL sp_account_statement(5, '1000000001', NULL, NULL);

-- 4b. CUSTOMER (user 2) xem sao kê '1000000001' (không sở hữu) -> KẾT QUẢ MONG ĐỢI: bị từ chối 'AUTH: permission denied'
CALL sp_account_statement(2, '1000000001', NULL, NULL);

-- 5b. ADMIN (user 6) xem sao kê '1000000001' (không có quyền HISTORY) -> KẾT QUẢ MONG ĐỢI: bị từ chối 'AUTH: permission denied'
CALL sp_account_statement(6, '1000000001', NULL, NULL);

-- 6c. TELLER (user 4) xem tài khoản '9999999999' không tồn tại -> KẾT QUẢ MONG ĐỢI: bị từ chối 'INPUT: account not found'
CALL sp_account_statement(4, '9999999999', NULL, NULL);

-- 7c. CUSTOMER (user 1) xem tài khoản '9999999999' không tồn tại -> KẾT QUẢ MONG ĐỢI: bị từ chối 'INPUT: account not found'
CALL sp_account_statement(1, '9999999999', NULL, NULL);

-- 8c. TELLER (user 4) truyền khoảng ngày sai (p_from > p_to) -> KẾT QUẢ MONG ĐỢI: bị từ chối 'INPUT: invalid date range'
CALL sp_account_statement(4, '1000000001', '2030-01-01 00:00:00', '2020-01-01 00:00:00');

-- 9c. TELLER (user 4) lọc từ năm 2030 trở đi -> KẾT QUẢ MONG ĐỢI: thành công, 0 dòng
CALL sp_account_statement(4, '1000000001', '2030-01-01 00:00:00', NULL);

-- ============================================================================
-- PHẦN D–F: KIỂM TRA sp_search_transfers
-- ============================================================================

-- 10d. AUDITOR (user 5) tra cứu toàn bộ giao dịch -> KẾT QUẢ MONG ĐỢI: thành công, 2 dòng (r-1 SUCCESS, r-2 FAILED)
CALL sp_search_transfers(5, NULL, NULL, NULL, NULL, NULL, NULL);

-- 11e. AUDITOR (user 5) lọc theo status = 'FAILED' -> KẾT QUẢ MONG ĐỢI: thành công, 1 dòng (r-2)
CALL sp_search_transfers(5, 'FAILED', NULL, NULL, NULL, NULL, NULL);

-- 12e. AUDITOR (user 5) lọc theo currency = 'USD' -> KẾT QUẢ MONG ĐỢI: thành công, 0 dòng
CALL sp_search_transfers(5, NULL, 'USD', NULL, NULL, NULL, NULL);

-- 13e. AUDITOR (user 5) lọc theo p_min_amount = 2000000 -> KẾT QUẢ MONG ĐỢI: thành công, 1 dòng (r-2)
CALL sp_search_transfers(5, NULL, NULL, 2000000, NULL, NULL, NULL);

-- 14e. AUDITOR (user 5) truyền status = 'DONE' không hợp lệ -> KẾT QUẢ MONG ĐỢI: bị từ chối 'INPUT: invalid status'
CALL sp_search_transfers(5, 'DONE', NULL, NULL, NULL, NULL, NULL);

-- 15e. AUDITOR (user 5) truyền p_min_amount > p_max_amount -> KẾT QUẢ MONG ĐỢI: bị từ chối 'INPUT: invalid amount range'
CALL sp_search_transfers(5, NULL, NULL, 10, 5, NULL, NULL);

-- 16f. CUSTOMER (user 1) tra cứu giao dịch của mình -> KẾT QUẢ MONG ĐỢI: thành công, 2 dòng
CALL sp_search_transfers(1, NULL, NULL, NULL, NULL, NULL, NULL);

-- 17f. CUSTOMER (user 2) tra cứu giao dịch liên quan đến mình -> KẾT QUẢ MONG ĐỢI: thành công, 2 dòng
CALL sp_search_transfers(2, NULL, NULL, NULL, NULL, NULL, NULL);

-- 18f. CUSTOMER (user 3) tra cứu giao dịch của mình -> KẾT QUẢ MONG ĐỢI: thành công, 0 dòng
CALL sp_search_transfers(3, NULL, NULL, NULL, NULL, NULL, NULL);

-- 19f. TELLER (user 4) tra cứu tất cả giao dịch -> KẾT QUẢ MONG ĐỢI: thành công, 2 dòng
CALL sp_search_transfers(4, NULL, NULL, NULL, NULL, NULL, NULL);

-- 20f. ADMIN (user 6) tra cứu giao dịch (không có quyền TRANSFER) -> KẾT QUẢ MONG ĐỢI: bị từ chối 'AUTH: permission denied'
CALL sp_search_transfers(6, NULL, NULL, NULL, NULL, NULL, NULL);

-- ============================================================================
-- PHẦN G–H: ĐỐI SOÁT VÀ TỔNG KẾT
-- ============================================================================

-- 21g. Kiểm tra view đối soát số dư BR8 -> KẾT QUẢ MONG ĐỢI: RỖNG (0 dòng)
SELECT * FROM v_balance_mismatch;

-- 22h. Đếm tổng số thủ tục lưu trữ trong bank_db -> KẾT QUẢ MONG ĐỢI: 9
SELECT COUNT(*) AS total_procedures
FROM information_schema.routines
WHERE routine_schema = 'bank_db'
  AND routine_type = 'PROCEDURE';
