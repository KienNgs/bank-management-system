-- ============================================================================
-- DỮ LIỆU PHÂN TÍCH MỞ RỘNG (DÙNG ĐỂ CHẠY 50 CÂU TRUY VẤN THỰC TẾ)
-- ============================================================================
-- Mục đích:
--   Nạp bổ sung người dùng, tài khoản và lịch sử giao dịch rải từ tháng 10–12/2026
--   mà KHÔNG làm thay đổi sql/06_seed.sql hay sql/install.sql.
--
-- Cách chạy (bằng tài khoản root, SAU khi đã cài đặt sql/install.sql):
--   mysql -u root -p --commands < demo/seed_analytics.sql
--   Hoặc trong mysql>:
--     source demo/seed_analytics.sql
--
-- Lưu ý:
--   - Chỉ chạy 1 lần trên CSDL bank_db vừa cài mới từ sql/install.sql.
--   - Mọi biến động số dư đều tuân thủ BR1–BR11 và khớp đối soát BR8 (0 sai lệch).
-- ============================================================================

USE bank_db;

SET @demo_hash = '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456';

-- ============================================================================
-- PHẦN 1: ĐĂNG KÝ 14 NGƯỜI DÙNG MỚI (user_id 7..20) & PHÂN VAI TRÒ ĐA DẠNG
-- ============================================================================
CALL sp_register_user(6, 'Trần Minh Khoa',   'khoa.tran@example.com',   '0905000007', @demo_hash, @u7);
CALL sp_register_user(6, 'Nguyễn Thảo Vy',   'vy.nguyen@example.com',   '0905000008', @demo_hash, @u8);
CALL sp_register_user(6, 'Lê Hoàng Nam',     'nam.le@example.com',      '0905000009', @demo_hash, @u9);
CALL sp_register_user(6, 'Phạm Thu Trang',   'trang.pham@example.com',  '0905000010', @demo_hash, @u10);
CALL sp_register_user(6, 'Đặng Quốc Bảo',    'bao.dang@example.com',    '0905000011', @demo_hash, @u11);
CALL sp_register_user(6, 'Vũ Ngọc Ánh',      'anh.vu@example.com',      '0905000012', @demo_hash, @u12);
CALL sp_register_user(6, 'Bùi Đức Thắng',    'thang.bui@example.com',   '0905000013', @demo_hash, @u13);
CALL sp_register_user(6, 'Đỗ Lan Phương',    'phuong.do@example.com',   '0905000014', @demo_hash, @u14);
CALL sp_register_user(6, 'Hoàng Gia Huy',    'huy.hoang@example.com',   '0905000015', @demo_hash, @u15);
CALL sp_register_user(6, 'Phan Thị Mai',     'mai.phan@example.com',    '0905000016', @demo_hash, @u16);
CALL sp_register_user(6, 'Ngô Văn Hùng',     'hung.ngo@example.com',    '0905000017', @demo_hash, @u17);
CALL sp_register_user(6, 'Lý Hải Yến',       'yen.ly@example.com',      '0905000018', @demo_hash, @u18);
CALL sp_register_user(6, 'Trương Công Minh', 'minh.truong@example.com', '0905000019', @demo_hash, @u19);
CALL sp_register_user(6, 'Đinh Quang Vinh',  'vinh.dinh@example.com',   '0905000020', @demo_hash, @u20);

-- Gán thêm vai trò để kiểm thử người dùng kiêm nhiều vai trò (N–N)
CALL sp_assign_role(6, @u7,  2); -- Trần Minh Khoa: CUSTOMER + TELLER
CALL sp_assign_role(6, @u8,  3); -- Nguyễn Thảo Vy: CUSTOMER + AUDITOR
CALL sp_assign_role(6, @u19, 2); -- Trương Công Minh: CUSTOMER + TELLER
CALL sp_assign_role(6, @u20, 4); -- Đinh Quang Vinh: CUSTOMER + ADMIN

-- ============================================================================
-- PHẦN 2: MỞ 18 TÀI KHOẢN MỚI (1000000007..1000000024)
-- (Lưu ý: @u18 và @u20 cố ý không mở tài khoản để phục vụ truy vấn thống kê)
-- ============================================================================

CALL sp_open_account(4, @u7 , 'VND', 'CHECKING', @acc7);
CALL sp_open_account(4, @u7 , 'USD', 'SAVINGS',  @acc8);
CALL sp_open_account(4, @u8 , 'VND', 'CHECKING', @acc9);
CALL sp_open_account(4, @u8 , 'USD', 'CHECKING', @acc10);
CALL sp_open_account(4, @u9 , 'VND', 'CHECKING', @acc11);
CALL sp_open_account(4, @u9 , 'USD', 'SAVINGS',  @acc12);
CALL sp_open_account(4, @u10, 'VND', 'SAVINGS',  @acc13);
CALL sp_open_account(4, @u10, 'USD', 'CHECKING', @acc14);
CALL sp_open_account(4, @u11, 'VND', 'CHECKING', @acc15);
CALL sp_open_account(4, @u12, 'VND', 'SAVINGS',  @acc16);
CALL sp_open_account(4, @u13, 'USD', 'CHECKING', @acc17);
CALL sp_open_account(4, @u14, 'VND', 'CHECKING', @acc18);
CALL sp_open_account(4, @u14, 'USD', 'SAVINGS',  @acc19);
CALL sp_open_account(4, @u15, 'VND', 'CHECKING', @acc20);
CALL sp_open_account(4, @u16, 'USD', 'SAVINGS',  @acc21);
CALL sp_open_account(4, @u17, 'VND', 'CHECKING', @acc22);
CALL sp_open_account(4, @u19, 'VND', 'CHECKING', @acc23);
CALL sp_open_account(4, @u19, 'USD', 'SAVINGS',  @acc24);

-- ============================================================================
-- PHẦN 3: NẠP DỮ LIỆU GIAO DỊCH LỊCH SỬ (THÁNG 10 – 12/2026)
-- ============================================================================

INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc7, 1, 'DEPOSIT', 80000000, 0, 80000000, '2026-10-02 09:00:00', NULL);
UPDATE ACCOUNT SET balance = 80000000 WHERE account_number = @acc7;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc8, 1, 'DEPOSIT', 500000, 0, 500000, '2026-10-02 09:10:00', NULL);
UPDATE ACCOUNT SET balance = 500000 WHERE account_number = @acc8;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc9, 1, 'DEPOSIT', 45000000, 0, 45000000, '2026-10-03 10:15:00', NULL);
UPDATE ACCOUNT SET balance = 45000000 WHERE account_number = @acc9;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc10, 1, 'DEPOSIT', 300000, 0, 300000, '2026-10-03 10:20:00', NULL);
UPDATE ACCOUNT SET balance = 300000 WHERE account_number = @acc10;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc11, 1, 'DEPOSIT', 30000000, 0, 30000000, '2026-10-04 14:00:00', NULL);
UPDATE ACCOUNT SET balance = 30000000 WHERE account_number = @acc11;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc12, 1, 'DEPOSIT', 150000, 0, 150000, '2026-10-04 14:10:00', NULL);
UPDATE ACCOUNT SET balance = 150000 WHERE account_number = @acc12;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc13, 1, 'DEPOSIT', 25000000, 0, 25000000, '2026-10-05 08:30:00', NULL);
UPDATE ACCOUNT SET balance = 25000000 WHERE account_number = @acc13;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc14, 1, 'DEPOSIT', 250000, 0, 250000, '2026-10-05 08:45:00', NULL);
UPDATE ACCOUNT SET balance = 250000 WHERE account_number = @acc14;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc15, 1, 'DEPOSIT', 18000000, 0, 18000000, '2026-10-06 11:00:00', NULL);
UPDATE ACCOUNT SET balance = 18000000 WHERE account_number = @acc15;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc16, 1, 'DEPOSIT', 2000000, 0, 2000000, '2026-10-06 11:30:00', NULL);
UPDATE ACCOUNT SET balance = 2000000 WHERE account_number = @acc16;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc17, 1, 'DEPOSIT', 400000, 0, 400000, '2026-10-07 15:00:00', NULL);
UPDATE ACCOUNT SET balance = 400000 WHERE account_number = @acc17;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc18, 1, 'DEPOSIT', 12000000, 0, 12000000, '2026-10-08 09:40:00', NULL);
UPDATE ACCOUNT SET balance = 12000000 WHERE account_number = @acc18;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc19, 1, 'DEPOSIT', 100000, 0, 100000, '2026-10-08 09:45:00', NULL);
UPDATE ACCOUNT SET balance = 100000 WHERE account_number = @acc19;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc20, 1, 'DEPOSIT', 6000000, 0, 6000000, '2026-10-09 10:00:00', NULL);
UPDATE ACCOUNT SET balance = 6000000 WHERE account_number = @acc20;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc23, 1, 'DEPOSIT', 9500000, 0, 9500000, '2026-10-10 13:20:00', NULL);
UPDATE ACCOUNT SET balance = 9500000 WHERE account_number = @acc23;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc24, 1, 'DEPOSIT', 180000, 0, 180000, '2026-10-10 13:30:00', NULL);
UPDATE ACCOUNT SET balance = 180000 WHERE account_number = @acc24;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc7, @acc9, 5000000, 'SUCCESS', 'Thanh toan hop dong thang 10', 'ana-tx-001', '2026-10-12 09:15:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc7, 2, 'DEBIT',  5000000, 80000000, 75000000, '2026-10-12 09:15:00', @tx_id),
       (@acc9, 2, 'CREDIT', 5000000, 45000000, 50000000, '2026-10-12 09:15:00', @tx_id);
UPDATE ACCOUNT SET balance = 75000000 WHERE account_number = @acc7;
UPDATE ACCOUNT SET balance = 50000000 WHERE account_number = @acc9;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc9, @acc11, 2500000, 'SUCCESS', 'Chuyen tien thue van phong', 'ana-tx-002', '2026-10-14 14:20:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc9, 3, 'DEBIT',  2500000, 50000000, 47500000, '2026-10-14 14:20:00', @tx_id),
       (@acc11, 2, 'CREDIT', 2500000, 30000000, 32500000, '2026-10-14 14:20:00', @tx_id);
UPDATE ACCOUNT SET balance = 47500000 WHERE account_number = @acc9;
UPDATE ACCOUNT SET balance = 32500000 WHERE account_number = @acc11;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES ('1000000001', @acc7, 3500000, 'SUCCESS', 'Thanh toan mua thiet bi', 'ana-tx-003', '2026-10-15 16:05:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES ('1000000001', 2, 'DEBIT',  3500000, 50000000, 46500000, '2026-10-15 16:05:00', @tx_id),
       (@acc7, 3, 'CREDIT', 3500000, 75000000, 78500000, '2026-10-15 16:05:00', @tx_id);
UPDATE ACCOUNT SET balance = 46500000 WHERE account_number = '1000000001';
UPDATE ACCOUNT SET balance = 78500000 WHERE account_number = @acc7;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc8, @acc10, 45000, 'SUCCESS', 'Thanh toan phi phan mem USD', 'ana-tx-004', '2026-10-18 11:30:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc8, 2, 'DEBIT',  45000, 500000, 455000, '2026-10-18 11:30:00', @tx_id),
       (@acc10, 2, 'CREDIT', 45000, 300000, 345000, '2026-10-18 11:30:00', @tx_id);
UPDATE ACCOUNT SET balance = 455000 WHERE account_number = @acc8;
UPDATE ACCOUNT SET balance = 345000 WHERE account_number = @acc10;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc11, @acc16, 1200000, 'SUCCESS', 'Gui tien ho tro gia dinh', 'ana-tx-005', '2026-10-20 19:00:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc11, 3, 'DEBIT',  1200000, 32500000, 31300000, '2026-10-20 19:00:00', @tx_id),
       (@acc16, 2, 'CREDIT', 1200000, 2000000, 3200000, '2026-10-20 19:00:00', @tx_id);
UPDATE ACCOUNT SET balance = 31300000 WHERE account_number = @acc11;
UPDATE ACCOUNT SET balance = 3200000 WHERE account_number = @acc16;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc15, @acc9, 99000000, 'FAILED', 'Tu choi: khong du so du', 'ana-tx-006', '2026-10-22 10:10:00');
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc7, @acc8, 1000000, 'FAILED', 'Tu choi: khac loai tien VND-USD', 'ana-tx-007', '2026-10-24 15:40:00');
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc9, 4, 'WITHDRAW', 3000000, 47500000, 44500000, '2026-10-27 09:00:00', NULL);
UPDATE ACCOUNT SET balance = 44500000 WHERE account_number = @acc9;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc15, 2, 'WITHDRAW', 2000000, 18000000, 16000000, '2026-10-28 16:30:00', NULL);
UPDATE ACCOUNT SET balance = 16000000 WHERE account_number = @acc15;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES ('1000000001', 3, 'DEPOSIT', 20000000, 46500000, 66500000, '2026-11-01 09:00:00', NULL);
UPDATE ACCOUNT SET balance = 66500000 WHERE account_number = '1000000001';
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc15, 3, 'DEPOSIT', 10000000, 16000000, 26000000, '2026-11-02 10:00:00', NULL);
UPDATE ACCOUNT SET balance = 26000000 WHERE account_number = @acc15;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc7, '1000000001', 4200000, 'SUCCESS', 'Hoan ung cong tac phi', 'ana-tx-008', '2026-11-03 10:30:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc7, 4, 'DEBIT',  4200000, 78500000, 74300000, '2026-11-03 10:30:00', @tx_id),
       ('1000000001', 4, 'CREDIT', 4200000, 66500000, 70700000, '2026-11-03 10:30:00', @tx_id);
UPDATE ACCOUNT SET balance = 74300000 WHERE account_number = @acc7;
UPDATE ACCOUNT SET balance = 70700000 WHERE account_number = '1000000001';
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc13, @acc15, 6000000, 'SUCCESS', 'Thanh toan hoa don hang hoa', 'ana-tx-009', '2026-11-05 14:45:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc13, 2, 'DEBIT',  6000000, 25000000, 19000000, '2026-11-05 14:45:00', @tx_id),
       (@acc15, 4, 'CREDIT', 6000000, 26000000, 32000000, '2026-11-05 14:45:00', @tx_id);
UPDATE ACCOUNT SET balance = 19000000 WHERE account_number = @acc13;
UPDATE ACCOUNT SET balance = 32000000 WHERE account_number = @acc15;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc7, @acc16, 850000, 'SUCCESS', 'Dong gop quy nhom thang 11', 'ana-tx-010', '2026-11-07 08:20:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc7, 5, 'DEBIT',  850000, 74300000, 73450000, '2026-11-07 08:20:00', @tx_id),
       (@acc16, 3, 'CREDIT', 850000, 3200000, 4050000, '2026-11-07 08:20:00', @tx_id);
UPDATE ACCOUNT SET balance = 73450000 WHERE account_number = @acc7;
UPDATE ACCOUNT SET balance = 4050000 WHERE account_number = @acc16;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES ('1000000002', @acc17, 60000, 'SUCCESS', 'Thanh toan dich vu thiet ke', 'ana-tx-011', '2026-11-09 13:15:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES ('1000000002', 2, 'DEBIT',  60000, 200000, 140000, '2026-11-09 13:15:00', @tx_id),
       (@acc17, 2, 'CREDIT', 60000, 400000, 460000, '2026-11-09 13:15:00', @tx_id);
UPDATE ACCOUNT SET balance = 140000 WHERE account_number = '1000000002';
UPDATE ACCOUNT SET balance = 460000 WHERE account_number = @acc17;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc17, @acc14, 95000, 'SUCCESS', 'Mua ban quyen phan mem', 'ana-tx-012', '2026-11-11 17:00:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc17, 3, 'DEBIT',  95000, 460000, 365000, '2026-11-11 17:00:00', @tx_id),
       (@acc14, 2, 'CREDIT', 95000, 250000, 345000, '2026-11-11 17:00:00', @tx_id);
UPDATE ACCOUNT SET balance = 365000 WHERE account_number = @acc17;
UPDATE ACCOUNT SET balance = 345000 WHERE account_number = @acc14;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc20, '1000000003', 4000000, 'SUCCESS', 'Chuyen so du truoc khi dong TK', 'ana-tx-013', '2026-11-12 09:50:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc20, 2, 'DEBIT',  4000000, 6000000, 2000000, '2026-11-12 09:50:00', @tx_id),
       ('1000000003', 2, 'CREDIT', 4000000, 20000000, 24000000, '2026-11-12 09:50:00', @tx_id);
UPDATE ACCOUNT SET balance = 2000000 WHERE account_number = @acc20;
UPDATE ACCOUNT SET balance = 24000000 WHERE account_number = '1000000003';
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc20, 3, 'WITHDRAW', 2000000, 2000000, 0, '2026-11-12 10:00:00', NULL);
UPDATE ACCOUNT SET balance = 0 WHERE account_number = @acc20;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES ('1000000005', '1000000006', 500000, 'FAILED', 'Tu choi: tai khoan dich FROZEN', 'ana-tx-014', '2026-11-14 11:20:00');
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc18, @acc9, 50000000, 'FAILED', 'Tu choi: khong du so du', 'ana-tx-015', '2026-11-16 15:10:00');
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc7, @acc9, 15000000, 'SUCCESS', 'Thanh toan don hang lon', 'ana-tx-016', '2026-11-18 09:30:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc7, 6, 'DEBIT',  15000000, 73450000, 58450000, '2026-11-18 09:30:00', @tx_id),
       (@acc9, 5, 'CREDIT', 15000000, 44500000, 59500000, '2026-11-18 09:30:00', @tx_id);
UPDATE ACCOUNT SET balance = 58450000 WHERE account_number = @acc7;
UPDATE ACCOUNT SET balance = 59500000 WHERE account_number = @acc9;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc9, @acc7, 1800000, 'SUCCESS', 'Hoan tien chiet khau', 'ana-tx-017', '2026-11-20 16:40:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc9, 6, 'DEBIT',  1800000, 59500000, 57700000, '2026-11-20 16:40:00', @tx_id),
       (@acc7, 7, 'CREDIT', 1800000, 58450000, 60250000, '2026-11-20 16:40:00', @tx_id);
UPDATE ACCOUNT SET balance = 57700000 WHERE account_number = @acc9;
UPDATE ACCOUNT SET balance = 60250000 WHERE account_number = @acc7;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc10, @acc12, 40000, 'SUCCESS', 'Chuyen tien tiet kiem USD', 'ana-tx-018', '2026-11-22 10:15:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc10, 3, 'DEBIT',  40000, 345000, 305000, '2026-11-22 10:15:00', @tx_id),
       (@acc12, 2, 'CREDIT', 40000, 150000, 190000, '2026-11-22 10:15:00', @tx_id);
UPDATE ACCOUNT SET balance = 305000 WHERE account_number = @acc10;
UPDATE ACCOUNT SET balance = 190000 WHERE account_number = @acc12;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc7, 8, 'WITHDRAW', 5000000, 60250000, 55250000, '2026-11-25 14:00:00', NULL);
UPDATE ACCOUNT SET balance = 55250000 WHERE account_number = @acc7;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc11, 4, 'DEPOSIT', 12000000, 31300000, 43300000, '2026-11-27 09:30:00', NULL);
UPDATE ACCOUNT SET balance = 43300000 WHERE account_number = @acc11;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc11, @acc12, 500000, 'FAILED', 'Tu choi: khac loai tien VND-USD', 'ana-tx-019', '2026-11-28 11:00:00');
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES ('1000000001', @acc13, 12000000, 'SUCCESS', 'Dong hoc phi hoc ky moi', 'ana-tx-020', '2026-12-01 08:45:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES ('1000000001', 5, 'DEBIT',  12000000, 70700000, 58700000, '2026-12-01 08:45:00', @tx_id),
       (@acc13, 3, 'CREDIT', 12000000, 19000000, 31000000, '2026-12-01 08:45:00', @tx_id);
UPDATE ACCOUNT SET balance = 58700000 WHERE account_number = '1000000001';
UPDATE ACCOUNT SET balance = 31000000 WHERE account_number = @acc13;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES ('1000000003', @acc16, 2500000, 'SUCCESS', 'Gui tien thuong cuoi nam', 'ana-tx-021', '2026-12-02 10:20:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES ('1000000003', 3, 'DEBIT',  2500000, 24000000, 21500000, '2026-12-02 10:20:00', @tx_id),
       (@acc16, 4, 'CREDIT', 2500000, 4050000, 6550000, '2026-12-02 10:20:00', @tx_id);
UPDATE ACCOUNT SET balance = 21500000 WHERE account_number = '1000000003';
UPDATE ACCOUNT SET balance = 6550000 WHERE account_number = @acc16;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc15, @acc7, 7500000, 'SUCCESS', 'Thanh toan tien thue nha', 'ana-tx-022', '2026-12-03 15:10:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc15, 5, 'DEBIT',  7500000, 32000000, 24500000, '2026-12-03 15:10:00', @tx_id),
       (@acc7, 9, 'CREDIT', 7500000, 55250000, 62750000, '2026-12-03 15:10:00', @tx_id);
UPDATE ACCOUNT SET balance = 24500000 WHERE account_number = @acc15;
UPDATE ACCOUNT SET balance = 62750000 WHERE account_number = @acc7;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc19, @acc24, 25000, 'SUCCESS', 'Chuyen tien cong tac USD', 'ana-tx-023', '2026-12-05 09:05:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc19, 2, 'DEBIT',  25000, 100000, 75000, '2026-12-05 09:05:00', @tx_id),
       (@acc24, 2, 'CREDIT', 25000, 180000, 205000, '2026-12-05 09:05:00', @tx_id);
UPDATE ACCOUNT SET balance = 75000 WHERE account_number = @acc19;
UPDATE ACCOUNT SET balance = 205000 WHERE account_number = @acc24;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc14, @acc8, 80000, 'SUCCESS', 'Thanh toan don hang quoc te', 'ana-tx-024', '2026-12-06 14:30:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc14, 3, 'DEBIT',  80000, 345000, 265000, '2026-12-06 14:30:00', @tx_id),
       (@acc8, 3, 'CREDIT', 80000, 455000, 535000, '2026-12-06 14:30:00', @tx_id);
UPDATE ACCOUNT SET balance = 265000 WHERE account_number = @acc14;
UPDATE ACCOUNT SET balance = 535000 WHERE account_number = @acc8;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc18, @acc7, 30000000, 'FAILED', 'Tu choi: khong du so du', 'ana-tx-025', '2026-12-07 11:15:00');
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc13, @acc15, 80000000, 'FAILED', 'Tu choi: khong du so du', 'ana-tx-026', '2026-12-08 16:00:00');
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES ('1000000005', '1000000003', 20000000, 'FAILED', 'Tu choi: khong du so du', 'ana-tx-027', '2026-12-09 10:45:00');
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc7, @acc11, 25000000, 'SUCCESS', 'Thanh toan hop dong cuoi nam', 'ana-tx-028', '2026-12-10 09:00:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc7, 10, 'DEBIT',  25000000, 62750000, 37750000, '2026-12-10 09:00:00', @tx_id),
       (@acc11, 5, 'CREDIT', 25000000, 43300000, 68300000, '2026-12-10 09:00:00', @tx_id);
UPDATE ACCOUNT SET balance = 37750000 WHERE account_number = @acc7;
UPDATE ACCOUNT SET balance = 68300000 WHERE account_number = @acc11;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc11, '1000000005', 3000000, 'SUCCESS', 'Chuyen khoan mua sam', 'ana-tx-029', '2026-12-11 13:50:00');
SET @tx_id = LAST_INSERT_ID();
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc11, 6, 'DEBIT',  3000000, 68300000, 65300000, '2026-12-11 13:50:00', @tx_id),
       ('1000000005', 2, 'CREDIT', 3000000, 5000000, 8000000, '2026-12-11 13:50:00', @tx_id);
UPDATE ACCOUNT SET balance = 65300000 WHERE account_number = @acc11;
UPDATE ACCOUNT SET balance = 8000000 WHERE account_number = '1000000005';
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc13, 4, 'WITHDRAW', 2500000, 31000000, 28500000, '2026-12-12 10:15:00', NULL);
UPDATE ACCOUNT SET balance = 28500000 WHERE account_number = @acc13;
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, changed_at, transfer_id)
VALUES (@acc9, 7, 'DEPOSIT', 15000000, 57700000, 72700000, '2026-12-13 09:00:00', NULL);
UPDATE ACCOUNT SET balance = 72700000 WHERE account_number = @acc9;
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES (@acc15, '1000000006', 50000, 'FAILED', 'Tu choi: khac tien te & FROZEN', 'ana-tx-030', '2026-12-13 15:20:00');
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES ('1000000001', @acc14, 100000, 'FAILED', 'Tu choi: khac loai tien VND-USD', 'ana-tx-031', '2026-12-14 09:40:00');
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key, created_at)
VALUES ('1000000001', @acc14, 100000, 'FAILED', 'Thu lai: khac loai tien VND-USD', 'ana-tx-032', '2026-12-14 09:52:00');

-- Chạy bổ sung một số giao dịch trực tiếp qua Stored Procedure (thời gian hiện tại)
CALL sp_deposit(4, @acc15, 3000000, @out_eno, @out_bal);
CALL sp_withdraw(4, @acc9, 1000000, @out_eno, @out_bal);
CALL sp_transfer(@u7, @acc7, @acc16, 650000, 'Chuyen khoan qua thu tuc sp_transfer', 'ana-tx-live-001', @out_tid, @out_st);
CALL sp_transfer(@u8, @acc9, @acc11, 1500000, 'Thanh toan dich vu thang 12', 'ana-tx-live-002', @out_tid, @out_st);

-- ============================================================================
-- PHẦN 4: CẬP NHẬT TRẠNG THÁI CUỐI KỲ (FROZEN & CLOSED)
-- ============================================================================
-- Đóng băng 2 tài khoản đang có số dư dương
CALL sp_set_account_status(6, @acc18, 'FROZEN');
CALL sp_set_account_status(6, @acc23, 'FROZEN');

-- Đóng 2 tài khoản có số dư = 0 (đúng quy tắc BR11)
CALL sp_set_account_status(6, @acc20, 'CLOSED');
CALL sp_set_account_status(6, @acc21, 'CLOSED');

-- ============================================================================
-- PHẦN 5: KIỂM TRA NHANH SAU KHI NẠP SEED MỞ RỘNG
-- ============================================================================
SELECT COUNT(*) AS tong_nguoi_dung FROM APP_USER;
SELECT status, currency_code, COUNT(*) AS so_tai_khoan, SUM(balance) AS tong_so_du
FROM ACCOUNT
GROUP BY status, currency_code
ORDER BY currency_code, status;

SELECT status, COUNT(*) AS so_giao_dich
FROM TRANSFER
GROUP BY status;

SELECT entry_type, COUNT(*) AS so_but_toan
FROM BALANCE_HISTORY
GROUP BY entry_type;

-- Kỳ vọng RỖNG (0 dòng sai lệch giữa ACCOUNT và BALANCE_HISTORY)
SELECT * FROM v_balance_mismatch;
