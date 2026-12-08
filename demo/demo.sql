-- KỊCH BẢN TRÌNH DIỄN BẢO VỆ ĐỒ ÁN CSDL (NHÓM 5)
-- Thứ tự nạp trước khi chạy kịch bản:
--   source sql/01_schema.sql
--   source sql/06_seed.sql
--   source sql/02_functions.sql
--   source sql/02_triggers.sql
--   source sql/03_procedures_admin.sql
--   source sql/03_procedures_money.sql
--   source sql/03_procedures_transfer.sql
--   source sql/04_reports.sql
--   source sql/05_security.sql
-- Cách chạy: đăng nhập bằng root với cờ --force --table rồi chạy từng đoạn (hoặc source demo/demo.sql):
--   mysql -u root -p --force --table
-- Cách reset để chạy lại từ đầu: nạp lại từ sql/01_schema.sql theo đúng thứ tự trên.
-- Lưu ý: KHÔNG bọc transaction ngoài vì các thủ tục tự quản lý START TRANSACTION/COMMIT bên trong.

USE bank_db;

-- === BƯỚC 1: Giới thiệu mô hình CSDL và dữ liệu mẫu ===
-- NÓI: Hệ thống gồm 9 bảng chuẩn hóa trên InnoDB; tiền lưu bằng BIGINT (đơn vị nhỏ nhất); phân quyền theo 4 vai trò RBAC.
-- KẾT QUẢ MONG ĐỢI: 9 bảng (BASE TABLE); 6 người dùng với vai trò CUSTOMER/TELLER/AUDITOR/ADMIN; 6 tài khoản (gồm '1000000004' số dư 0 và '1000000006' FROZEN).
SELECT COUNT(*) AS total_tables
FROM information_schema.tables
WHERE table_schema = 'bank_db' AND table_type = 'BASE TABLE';

SELECT 'CURRENCY' AS table_name, COUNT(*) AS row_count FROM CURRENCY
UNION ALL SELECT 'ROLE', COUNT(*) FROM ROLE
UNION ALL SELECT 'PERMISSION', COUNT(*) FROM PERMISSION
UNION ALL SELECT 'ROLE_PERMISSION', COUNT(*) FROM ROLE_PERMISSION
UNION ALL SELECT 'APP_USER', COUNT(*) FROM APP_USER
UNION ALL SELECT 'USER_ROLE', COUNT(*) FROM USER_ROLE
UNION ALL SELECT 'ACCOUNT', COUNT(*) FROM ACCOUNT
UNION ALL SELECT 'BALANCE_HISTORY', COUNT(*) FROM BALANCE_HISTORY
UNION ALL SELECT 'TRANSFER', COUNT(*) FROM TRANSFER;

SELECT account_number, user_id, currency_code, account_type, balance, status
FROM ACCOUNT
ORDER BY account_number;

SELECT u.user_id, u.full_name, r.role_name
FROM APP_USER u
INNER JOIN USER_ROLE ur ON u.user_id = ur.user_id
INNER JOIN ROLE r ON ur.role_id = r.role_id
ORDER BY u.user_id;

-- === BƯỚC 2: Ràng buộc do CSDL tự bảo vệ (BR1, BR2, BR3, BR8, BR10, BR11) ===
-- NÓI: Ngay cả khi thao tác trực tiếp bằng SQL, tầng lược đồ vẫn tự chặn mọi dữ liệu sai quy tắc nghiệp vụ.
-- KẾT QUẢ MONG ĐỢI: Cả 6 lệnh đều bị từ chối với lỗi CHECK (3819) hoặc UNIQUE (1062).

-- BR1: Số dư không âm (balance = -1) -> KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 3819 chk_account_balance_nonneg)
INSERT INTO ACCOUNT (account_number, user_id, currency_code, account_type, balance, status)
VALUES ('9000000001', 4, 'VND', 'CHECKING', -1, 'ACTIVE');

-- BR2: Số tiền giao dịch phải > 0 (amount = 0) -> KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 3819 chk_transfer_amount_pos)
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
VALUES ('1000000001', '1000000003', 0, 'PENDING', 'demo BR2', 'demo-br2');

-- BR3: Tài khoản nguồn phải khác tài khoản đích -> KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 3819 chk_transfer_diff_accounts)
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
VALUES ('1000000001', '1000000001', 100, 'PENDING', 'demo BR3', 'demo-br3');

-- BR10: Email người dùng phải duy nhất -> KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1062 uq_app_user_email)
INSERT INTO APP_USER (full_name, email, phone, password_hash)
VALUES ('Demo Dup Email', 'an.nguyen@example.com', '0999888777', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456');

-- BR11: Mỗi người dùng tối đa 1 tài khoản cho mỗi loại tiền -> KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 1062 uq_account_user_currency)
INSERT INTO ACCOUNT (account_number, user_id, currency_code, account_type, balance, status)
VALUES ('9000000002', 1, 'VND', 'SAVINGS', 0, 'ACTIVE');

-- BR8: Công thức lịch sử số dư sai (DEPOSIT 100 nhưng balance_after không đổi) -> KẾT QUẢ MONG ĐỢI: bị từ chối (ERROR 3819 chk_bh_balance_math)
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, transfer_id)
VALUES ('1000000001', 2, 'DEPOSIT', 100, 50000000, 50000000, NULL);

-- === BƯỚC 3: Chuyển tiền nguyên tử thành công (FR4, FR5) ===
-- NÓI: Thủ tục sp_transfer khóa hai tài khoản theo thứ tự tăng dần, trừ nguồn, cộng đích, ghi 2 dòng lịch sử và đánh dấu SUCCESS trong cùng 1 giao dịch.
-- KẾT QUẢ MONG ĐỢI: @t = 1, @s = 'SUCCESS'; '1000000001' còn 49.000.000, '1000000003' tăng lên 21.000.000; có đúng 2 dòng DEBIT và CREDIT gắn transfer_id = 1.
CALL sp_transfer(1, '1000000001', '1000000003', 1000000, 'demo', 'demo-1', @t, @s);
SELECT @t AS transfer_id, @s AS transfer_status;

SELECT account_number, balance
FROM ACCOUNT
WHERE account_number IN ('1000000001', '1000000003')
ORDER BY account_number;

SELECT account_number, entry_no, entry_type, change_amount, balance_before, balance_after, transfer_id
FROM BALANCE_HISTORY
WHERE transfer_id = @t
ORDER BY account_number;

-- === BƯỚC 4: Chống gửi lặp với idempotency_key (BR6) ===
-- NÓI: Khi mạng chập chờn và client gửi lại đúng yêu cầu với cùng idempotency_key, hệ thống trả về giao dịch cũ mà không trừ tiền lần thứ hai.
-- KẾT QUẢ MONG ĐỢI: @t2 = 1, @s2 = 'SUCCESS'; số dư '1000000001' vẫn là 49.000.000, '1000000003' vẫn là 21.000.000; COUNT(TRANSFER) vẫn bằng 1.
CALL sp_transfer(1, '1000000001', '1000000003', 1000000, 'demo', 'demo-1', @t2, @s2);
SELECT @t2 AS transfer_id, @s2 AS transfer_status;

SELECT account_number, balance
FROM ACCOUNT
WHERE account_number IN ('1000000001', '1000000003')
ORDER BY account_number;

SELECT COUNT(*) AS total_transfers FROM TRANSFER;

-- === BƯỚC 5: Từ chối giao dịch vi phạm nghiệp vụ và ghi vết FAILED ===
-- NÓI: Các lỗi nghiệp vụ (vượt số dư, tài khoản FROZEN, khác loại tiền) đều hoàn tác toàn bộ biến động số dư nhưng vẫn lưu 1 dòng TRANSFER trạng thái FAILED để kiểm toán.
-- KẾT QUẢ MONG ĐỢI: Cả 3 lệnh bị từ chối (STATE / BR4 / BR5); sau mỗi lần đều có thêm 1 dòng FAILED trong TRANSFER và số dư các tài khoản giữ nguyên.

-- 5a. Vượt số dư -> KẾT QUẢ MONG ĐỢI: bị từ chối ('STATE: insufficient funds'), TRANSFER có 1 dòng FAILED ('demo-over')
CALL sp_transfer(1, '1000000001', '1000000003', 999999999999, 'demo over', 'demo-over', @t, @s);
SELECT transfer_id, from_account, to_account, amount, status, idempotency_key FROM TRANSFER WHERE status = 'FAILED' ORDER BY transfer_id;
SELECT account_number, balance FROM ACCOUNT WHERE account_number IN ('1000000001', '1000000003') ORDER BY account_number;

-- 5b. Chuyển sang tài khoản FROZEN '1000000006' -> KẾT QUẢ MONG ĐỢI: bị từ chối ('STATE: destination account is not ACTIVE'), TRANSFER có 2 dòng FAILED
CALL sp_transfer(1, '1000000002', '1000000006', 100, 'demo frozen', 'demo-frozen', @t, @s);
SELECT transfer_id, from_account, to_account, amount, status, idempotency_key FROM TRANSFER WHERE status = 'FAILED' ORDER BY transfer_id;
SELECT account_number, balance FROM ACCOUNT WHERE account_number IN ('1000000002', '1000000006') ORDER BY account_number;

-- 5c. Chuyển khác loại tiền tệ VND -> USD -> KẾT QUẢ MONG ĐỢI: bị từ chối ('STATE: accounts must use the same currency'), TRANSFER có 3 dòng FAILED
CALL sp_transfer(1, '1000000001', '1000000002', 1000, 'demo diff cur', 'demo-cur', @t, @s);
SELECT transfer_id, from_account, to_account, amount, status, idempotency_key FROM TRANSFER WHERE status = 'FAILED' ORDER BY transfer_id;
SELECT account_number, balance FROM ACCOUNT WHERE account_number IN ('1000000001', '1000000002') ORDER BY account_number;

-- === BƯỚC 6: Lịch sử số dư và giao dịch SUCCESS bất biến (BR7, BR9) ===
-- NÓI: Trigger bảo vệ tính bất biến: không ai có thể sửa hoặc xóa lịch sử biến động số dư và giao dịch đã thành công.
-- KẾT QUẢ MONG ĐỢI: Cả 4 lệnh bị từ chối bởi trigger (ERROR 1644 với nhãn BR7 / BR9).
UPDATE BALANCE_HISTORY SET change_amount = 1 WHERE account_number = '1000000001' AND entry_no = 1;
DELETE FROM BALANCE_HISTORY WHERE account_number = '1000000001' AND entry_no = 1;
UPDATE TRANSFER SET amount = 1 WHERE idempotency_key = 'demo-1';
DELETE FROM TRANSFER WHERE idempotency_key = 'demo-1';

-- === BƯỚC 7: Nạp, rút (TELLER) và quy tắc đóng tài khoản (BR12) ===
-- NÓI: Giao dịch viên (TELLER) nạp/rút tạo lịch sử đồng bộ với số dư; đóng tài khoản bắt buộc số dư phải bằng 0.
-- KẾT QUẢ MONG ĐỢI:
--   sp_deposit(4, ...) thành công -> '1000000001' lên 49.500.000;
--   sp_withdraw(4, ...) thành công -> '1000000001' còn 49.300.000;
--   actor 1 gọi sp_deposit bị từ chối ('AUTH: permission denied');
--   đóng '1000000001' (còn số dư) bị từ chối ('BR12: account balance must be 0 to close');
--   đóng '1000000004' (số dư 0) thành công -> status = 'CLOSED'.
CALL sp_deposit(4, '1000000001', 500000, @e, @b);
SELECT @e AS deposit_entry, @b AS balance_after_deposit;

CALL sp_withdraw(4, '1000000001', 200000, @e, @b);
SELECT @e AS withdraw_entry, @b AS balance_after_withdraw;

CALL sp_deposit(1, '1000000001', 1000, @e, @b);
CALL sp_set_account_status(6, '1000000001', 'CLOSED');
CALL sp_set_account_status(6, '1000000004', 'CLOSED');
SELECT account_number, balance, status FROM ACCOUNT WHERE account_number IN ('1000000001', '1000000004') ORDER BY account_number;

-- === BƯỚC 8: Phân quyền nghiệp vụ qua RBAC (FR6) ===
-- NÓI: Thủ tục luôn kiểm tra quyền qua fn_has_permission trước khi thực thi nghiệp vụ.
-- KẾT QUẢ MONG ĐỢI: Cả 2 lệnh bị từ chối ('AUTH: permission denied').
CALL sp_set_account_status(1, '1000000003', 'FROZEN');
CALL sp_transfer(5, '1000000001', '1000000003', 100, 'auditor try', 'demo-aud', @t, @s);

-- === BƯỚC 9: Báo cáo và kiểm tra tổng số dư hệ thống ===
-- NÓI: Hỗ trợ xuất sao kê tài khoản, lọc giao dịch theo trạng thái và kiểm tra bảo toàn tổng tiền trong hệ thống.
-- KẾT QUẢ MONG ĐỢI:
--   sp_account_statement(1, '1000000001', NULL, NULL) trả về 4 dòng (khởi tạo + DEBIT + DEPOSIT + WITHDRAW);
--   sp_search_transfers(5, 'FAILED', ...) trả về 3 dòng FAILED;
--   v_balance_mismatch trả về rỗng;
--   tổng số dư ban đầu 75.250.000, chuyển tiền không làm đổi tổng, cộng thêm +500.000 nạp và -200.000 rút ở Bước 7 -> SUM(balance) = 75.550.000.
CALL sp_account_statement(1, '1000000001', NULL, NULL);
CALL sp_search_transfers(5, 'FAILED', NULL, NULL, NULL, NULL, NULL);
SELECT * FROM v_balance_mismatch;
SELECT SUM(balance) AS total_system_balance FROM ACCOUNT;

-- === BƯỚC 10: Đối soát cuối theo BR8 ===
-- NÓI: Kiểm tra chéo lần cuối giữa bảng ACCOUNT và dòng mới nhất của BALANCE_HISTORY trên toàn hệ thống.
-- KẾT QUẢ MONG ĐỢI: RỖNG (0 dòng sai lệch).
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

-- === BƯỚC 11: Hướng dẫn trình diễn khóa đồng thời và chống bế tắc (chỉ chạy tay trên 2 cửa sổ) ===
-- NÓI: Để chứng minh an toàn đồng thời (NFR2), ta mở HAI kết nối mysql song song để thử khóa hàng và chuyển tiền chéo.
--
-- [Thí nghiệm 1: Khóa dòng chờ xác nhận]
--   Cửa sổ 1:
--     USE bank_db;
--     START TRANSACTION;
--     SELECT * FROM ACCOUNT WHERE account_number = '1000000001' FOR UPDATE;
--     -- (Giữ nguyên giao dịch, chưa COMMIT)
--   Cửa sổ 2:
--     USE bank_db;
--     CALL sp_transfer(1, '1000000001', '1000000003', 100, 'cc', 'demo-2', @t, @s);
--     -- KẾT QUẢ MONG ĐỢI: Cửa sổ 2 bị treo chờ khóa dòng trên '1000000001'.
--   Cửa sổ 1:
--     COMMIT;
--     -- KẾT QUẢ MONG ĐỢI: Ngay sau khi Cửa sổ 1 COMMIT, Cửa sổ 2 hoàn tất và trả @s = 'SUCCESS'.
--
-- [Thí nghiệm 2: Chuyển chéo A -> B và B -> A]
--   Cửa sổ 1: CALL sp_transfer(1, '1000000001', '1000000003', 100, 'A->B', 'demo-ab', @t, @s);
--   Cửa sổ 2: CALL sp_transfer(2, '1000000003', '1000000001', 100, 'B->A', 'demo-ba', @t, @s);
--   -- Giải thích: sp_transfer luôn khóa tài khoản có account_number nhỏ hơn trước ('1000000001' trước '1000000003'),
--   -- nên hai giao dịch xếp hàng tuần tự và không tạo chu trình chờ (không deadlock, NFR2); nếu vẫn gặp 1213, thủ tục tự thử lại tối đa 3 lần.
--   -- KẾT QUẢ MONG ĐỢI: Cả hai giao dịch đều trả về 'SUCCESS', số dư hai tài khoản khớp chính xác.
