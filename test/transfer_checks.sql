-- Kiểm tra sp_transfer.
-- Cách chạy: nạp mới theo thứ tự 01_schema, 06_seed, 02_functions, 02_triggers, 03_procedures_transfer,
-- rồi chạy file này. File làm thay đổi dữ liệu thật (thủ tục tự dùng giao dịch), nên chạy lại thì phải nạp lại từ 01_schema.sql.
-- Dữ liệu seed: user 1 sở hữu '1000000001' (VND 50.000.000) và '1000000002' (USD, 200.000);
-- user 2 sở hữu '1000000003' (VND 20.000.000) và '1000000004' (USD, 0);
-- user 3 sở hữu '1000000005' (VND 5.000.000) và '1000000006' (USD, 50.000, FROZEN); user 4 là TELLER.
USE bank_db;

-- 1. Thành công. KẾT QUẢ MONG ĐỢI: @t = 1, @s = SUCCESS
CALL sp_transfer(1, '1000000001', '1000000003', 1000000, 'rent', 'key-001', @t, @s);
SELECT @t, @s;

-- 2. Gửi lại đúng khóa và tham số. MONG ĐỢI: @t = 1, @s = SUCCESS, không trừ tiền lần nữa
CALL sp_transfer(1, '1000000001', '1000000003', 1000000, 'rent', 'key-001', @t, @s);
SELECT @t, @s;
-- MONG ĐỢI: 1
SELECT COUNT(*) AS so_giao_dich FROM TRANSFER;

-- 3. Cùng khóa, khác số tiền. MONG ĐỢI lỗi: INPUT: idempotency key da duoc su dung voi tham so khac
CALL sp_transfer(1, '1000000001', '1000000003', 2000000, 'rent', 'key-001', @t, @s);

-- 4. Không đủ số dư. MONG ĐỢI lỗi: STATE: so du khong du (và có một dòng FAILED, số dư không đổi)
CALL sp_transfer(1, '1000000001', '1000000003', 999999999999, 'x', 'key-002', @t, @s);

-- 5. Không phải chủ tài khoản nguồn. MONG ĐỢI lỗi: AUTH: nguoi thuc hien khong so huu tai khoan nguon
CALL sp_transfer(2, '1000000001', '1000000003', 100, 'x', 'key-003', @t, @s);

-- 6. Giao dịch viên không có quyền chuyển tiền. MONG ĐỢI lỗi: AUTH: khong co quyen thuc hien
CALL sp_transfer(4, '1000000001', '1000000003', 100, 'x', 'key-003', @t, @s);

-- 7. Tài khoản đích bị FROZEN. MONG ĐỢI lỗi: STATE: tai khoan dich khong o trang thai ACTIVE (có dòng FAILED)
CALL sp_transfer(3, '1000000005', '1000000006', 100, 'x', 'key-004', @t, @s);

-- 8. Khác loại tiền (VND sang USD). MONG ĐỢI lỗi: STATE: hai tai khoan phai cung loai tien te (có dòng FAILED)
CALL sp_transfer(1, '1000000001', '1000000002', 100, 'x', 'key-005', @t, @s);

-- 9. Nguồn trùng đích. MONG ĐỢI lỗi: INPUT: tai khoan nguon va dich phai khac nhau
CALL sp_transfer(1, '1000000001', '1000000001', 100, 'x', 'key-006', @t, @s);

-- 10. Số tiền bằng 0. MONG ĐỢI lỗi: INPUT: so tien phai lon hon 0
CALL sp_transfer(1, '1000000001', '1000000003', 0, 'x', 'key-006', @t, @s);

-- 11. Tài khoản đích không tồn tại. MONG ĐỢI lỗi: INPUT: khong tim thay tai khoan dich
CALL sp_transfer(1, '1000000001', '9999999999', 100, 'x', 'key-007', @t, @s);

-- 12. Số dư. MONG ĐỢI: '1000000001' = 49000000, '1000000003' = 21000000, '1000000006' vẫn 50000
SELECT account_number, balance, status FROM ACCOUNT ORDER BY account_number;

-- 13. Danh sách giao dịch. MONG ĐỢI 4 dòng: key-001 SUCCESS; key-002, key-004, key-005 đều FAILED
SELECT transfer_id, from_account, to_account, amount, status, idempotency_key FROM TRANSFER ORDER BY transfer_id;

-- 14. Lịch sử của giao dịch 1. MONG ĐỢI 2 dòng:
--     ('1000000001', 2, DEBIT,  1000000, 50000000, 49000000, 1)
--     ('1000000003', 2, CREDIT, 1000000, 20000000, 21000000, 1)
SELECT account_number, entry_no, entry_type, change_amount, balance_before, balance_after, transfer_id
FROM BALANCE_HISTORY WHERE transfer_id = 1 ORDER BY account_number;

-- 15. Tổng tiền hệ thống không đổi. MONG ĐỢI: 75250000
SELECT SUM(balance) AS tong_so_du FROM ACCOUNT;

-- 16. Đối soát BR8. MONG ĐỢI: RỖNG
SELECT a.account_number, a.balance
FROM ACCOUNT a
WHERE a.balance <> COALESCE((SELECT h.balance_after FROM BALANCE_HISTORY h
                             WHERE h.account_number = a.account_number
                             ORDER BY h.entry_no DESC LIMIT 1), 0);