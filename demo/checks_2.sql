-- CÁCH CHẠY:
--   mysql -u root -p --force --table
--   Trong dấu nhắc mysql>, chạy lần lượt theo thứ tự:
--     source sql/01_schema.sql
--     source sql/06_seed.sql
--     source sql/02_functions.sql
--     source sql/02_triggers.sql
--     source demo/day2_checks.sql
-- Lưu ý: Phải dùng --force để các lệnh cố tình vi phạm ở Phần B không làm dừng cả file.

USE bank_db;

-- ============================================================================
-- PHẦN A: KIỂM TRA HÀM PHÂN QUYỀN VÀ SỞ HỮU TÀI KHOẢN
-- ============================================================================

-- 1. RBAC (CUSTOMER): user 1 có quyền TRANSFER/CREATE -> KẾT QUẢ MONG ĐỢI: thành công, trả về 1
SELECT fn_has_permission(1, 'TRANSFER', 'CREATE') AS ket_qua;

-- 2. RBAC (CUSTOMER): user 1 không có quyền ACCOUNT/FREEZE -> KẾT QUẢ MONG ĐỢI: thành công, trả về 0
SELECT fn_has_permission(1, 'ACCOUNT', 'FREEZE') AS ket_qua;

-- 3. RBAC (TELLER): user 4 có quyền DEPOSIT/CREATE -> KẾT QUẢ MONG ĐỢI: thành công, trả về 1
SELECT fn_has_permission(4, 'DEPOSIT', 'CREATE') AS ket_qua;

-- 4. RBAC (TELLER): user 4 không có quyền TRANSFER/CREATE -> KẾT QUẢ MONG ĐỢI: thành công, trả về 0
SELECT fn_has_permission(4, 'TRANSFER', 'CREATE') AS ket_qua;

-- 5. RBAC (AUDITOR): user 5 có quyền ACCOUNT/READ_ALL -> KẾT QUẢ MONG ĐỢI: thành công, trả về 1
SELECT fn_has_permission(5, 'ACCOUNT', 'READ_ALL') AS ket_qua;

-- 6. RBAC (AUDITOR): user 5 không có quyền TRANSFER/CREATE -> KẾT QUẢ MONG ĐỢI: thành công, trả về 0
SELECT fn_has_permission(5, 'TRANSFER', 'CREATE') AS ket_qua;

-- 7. RBAC (AUDITOR): user 5 không có quyền DEPOSIT/CREATE -> KẾT QUẢ MONG ĐỢI: thành công, trả về 0
SELECT fn_has_permission(5, 'DEPOSIT', 'CREATE') AS ket_qua;

-- 8. RBAC (ADMIN): user 6 có quyền ACCOUNT/FREEZE -> KẾT QUẢ MONG ĐỢI: thành công, trả về 1
SELECT fn_has_permission(6, 'ACCOUNT', 'FREEZE') AS ket_qua;

-- 9. RBAC (ADMIN): user 6 có quyền ACCOUNT/CLOSE -> KẾT QUẢ MONG ĐỢI: thành công, trả về 1
SELECT fn_has_permission(6, 'ACCOUNT', 'CLOSE') AS ket_qua;

-- 10. RBAC (ADMIN): user 6 không có quyền TRANSFER/CREATE -> KẾT QUẢ MONG ĐỢI: thành công, trả về 0
SELECT fn_has_permission(6, 'TRANSFER', 'CREATE') AS ket_qua;

-- 11. RBAC: user 999 không tồn tại -> KẾT QUẢ MONG ĐỢI: thành công, trả về 0
SELECT fn_has_permission(999, 'ACCOUNT', 'READ_OWN') AS ket_qua;

-- 12. Sở hữu tài khoản: user 1 sở hữu '1000000001' -> KẾT QUẢ MONG ĐỢI: thành công, trả về 1
SELECT fn_owns_account(1, '1000000001') AS ket_qua;

-- 13. Sở hữu tài khoản: user 1 không sở hữu '1000000003' -> KẾT QUẢ MONG ĐỢI: thành công, trả về 0
SELECT fn_owns_account(1, '1000000003') AS ket_qua;

-- 14. Sở hữu tài khoản: user 2 sở hữu '1000000003' -> KẾT QUẢ MONG ĐỢI: thành công, trả về 1
SELECT fn_owns_account(2, '1000000003') AS ket_qua;

-- 15. Sở hữu tài khoản: tài khoản '9999999999' không tồn tại -> KẾT QUẢ MONG ĐỢI: thành công, trả về 0
SELECT fn_owns_account(1, '9999999999') AS ket_qua;

-- ============================================================================
-- PHẦN B: KIỂM TRA TRIGGER (bọc trong TRANSACTION + ROLLBACK)
-- ============================================================================
START TRANSACTION;

-- 1. BR4 (trg_bh_before_insert_active): Nạp vào tài khoản FROZEN '1000000006'
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo BR4 ('BR4: account is not ACTIVE')
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, transfer_id)
VALUES ('1000000006', 2, 'DEPOSIT', 100, 50000, 50100, NULL);

-- 2. BR4 (trg_transfer_before_insert): Chuyển từ tài khoản nguồn FROZEN '1000000006' sang '1000000002' (cùng USD)
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo BR4 ('BR4: account is not ACTIVE')
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
VALUES ('1000000006', '1000000002', 100, 'PENDING', 'Test BR4 frozen source', 'd2-frozen-src');

-- 3. BR4 (trg_transfer_before_insert): Chuyển từ '1000000002' sang tài khoản đích FROZEN '1000000006' (cùng USD)
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo BR4 ('BR4: account is not ACTIVE')
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
VALUES ('1000000002', '1000000006', 100, 'PENDING', 'Test BR4 frozen dest', 'd2-frozen-dst');

-- 4. BR5 (trg_transfer_before_insert): Chuyển tiền khác loại tiền tệ ('1000000001' VND -> '1000000002' USD)
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo BR5 ('BR5: accounts must use the same currency')
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
VALUES ('1000000001', '1000000002', 100, 'PENDING', 'Test BR5 diff currency', 'd2-cur');

-- 5. BR4 + BR5: Chuyển tiền hợp lệ cùng VND và đều ACTIVE
-- KẾT QUẢ MONG ĐỢI: thành công
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
VALUES ('1000000001', '1000000003', 1000, 'PENDING', 'Test valid pending transfer', 'd2-ok');

-- 6. BR4 + BR5 (ngoại lệ FAILED): Ghi nhận một giao dịch FAILED dù khác loại tiền tệ
-- Lý do: dòng FAILED chỉ ghi lại một lần thử bị từ chối, không di chuyển tiền nên trigger cố ý không chặn.
-- KẾT QUẢ MONG ĐỢI: thành công
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
VALUES ('1000000001', '1000000002', 100, 'FAILED', 'Log failed cross-currency attempt', 'd2-failed-log');

-- 7. BR9 (trg_transfer_no_update_success): Chuyển trạng thái PENDING -> SUCCESS
-- KẾT QUẢ MONG ĐỢI: thành công
UPDATE TRANSFER
SET status = 'SUCCESS'
WHERE idempotency_key = 'd2-ok';

-- 8. BR9 (trg_transfer_no_update_success): Sửa giao dịch đã SUCCESS
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo BR9 ('BR9: a SUCCESS transfer cannot be modified; create a new transfer to refund')
UPDATE TRANSFER
SET description = 'edit'
WHERE idempotency_key = 'd2-ok';

-- 9. BR9 (trg_transfer_no_delete_success): Xóa giao dịch đã SUCCESS
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo BR9 ('BR9: a SUCCESS transfer cannot be deleted')
DELETE FROM TRANSFER
WHERE idempotency_key = 'd2-ok';

-- 10a. BR9: Tạo giao dịch PENDING mới để thử chuyển sang FAILED rồi xóa
-- KẾT QUẢ MONG ĐỢI: thành công
INSERT INTO TRANSFER (from_account, to_account, amount, status, description, idempotency_key)
VALUES ('1000000001', '1000000003', 500, 'PENDING', 'Test pending to failed then delete', 'd2-ok2');

-- 10b. BR9: Chuyển trạng thái PENDING -> FAILED
-- KẾT QUẢ MONG ĐỢI: thành công
UPDATE TRANSFER
SET status = 'FAILED'
WHERE idempotency_key = 'd2-ok2';

-- 10c. BR9: Xóa giao dịch ở trạng thái FAILED (không phải SUCCESS nên được phép)
-- KẾT QUẢ MONG ĐỢI: thành công
DELETE FROM TRANSFER
WHERE idempotency_key = 'd2-ok2';

-- 11. BR7 (trg_bh_no_update): Sửa dòng lịch sử số dư
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo BR7 ('BR7: balance history is append-only')
UPDATE BALANCE_HISTORY
SET changed_at = NOW()
WHERE account_number = '1000000001' AND entry_no = 1;

-- 12. BR7 (trg_bh_no_delete): Xóa dòng lịch sử số dư
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo BR7 ('BR7: balance history is append-only')
DELETE FROM BALANCE_HISTORY
WHERE account_number = '1000000001' AND entry_no = 1;

-- 13. BR12 (trg_account_before_update_close): Đóng tài khoản '1000000001' còn số dư 50.000.000
-- KẾT QUẢ MONG ĐỢI: bị từ chối với thông báo BR12 ('BR12: account balance must be 0 to close')
UPDATE ACCOUNT
SET status = 'CLOSED'
WHERE account_number = '1000000001';

-- 14. BR12 (trg_account_before_update_close): Đóng tài khoản '1000000004' có số dư 0
-- KẾT QUẢ MONG ĐỢI: thành công
UPDATE ACCOUNT
SET status = 'CLOSED'
WHERE account_number = '1000000004';

-- 15. BR12: Đóng băng tài khoản '1000000003' còn số dư (chỉ CLOSED mới yêu cầu số dư = 0)
-- KẾT QUẢ MONG ĐỢI: thành công
UPDATE ACCOUNT
SET status = 'FROZEN'
WHERE account_number = '1000000003';

ROLLBACK;

-- ============================================================================
-- PHẦN C: TRUY VẤN KIỂM TRA TỔNG QUÁT
-- ============================================================================

-- a. Đếm số trigger trong bank_db (KẾT QUẢ MONG ĐỢI: 7)
SELECT COUNT(*) AS total_triggers
FROM information_schema.triggers
WHERE trigger_schema = 'bank_db';

-- b. Liệt kê chi tiết 7 trigger (KẾT QUẢ MONG ĐỢI: 7 dòng, tên khớp 02_triggers.sql)
SELECT trigger_name, event_object_table, action_timing, event_manipulation
FROM information_schema.triggers
WHERE trigger_schema = 'bank_db'
ORDER BY event_object_table, trigger_name;

-- c. Đếm số hàm trong bank_db (KẾT QUẢ MONG ĐỢI: 2)
SELECT COUNT(*) AS total_functions
FROM information_schema.routines
WHERE routine_schema = 'bank_db'
  AND routine_type = 'FUNCTION';

-- d. Kiểm tra dữ liệu nguyên trạng sau ROLLBACK
-- KẾT QUẢ MONG ĐỢI: total_transfers = 0; tất cả ACCOUNT đều ACTIVE trừ '1000000006' là FROZEN
SELECT COUNT(*) AS total_transfers
FROM TRANSFER;

SELECT account_number, status
FROM ACCOUNT
ORDER BY account_number;

-- e. Đối soát BR8: số dư ACCOUNT phải khớp balance_after của dòng mới nhất trong BALANCE_HISTORY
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
