-- ============================================================================
-- BANK_DB — Nhóm 4 (Câu 31 - 40) — Thành viên 4: Kiểm toán, Đối soát & Phát hiện bất thường
-- Cách chạy trên MySQL local:
--   1) Chạy sql/install.sql
--   2) Chạy demo/seed_analytics.sql
--   3) Chạy demo/04_kiem_toan_bat_thuong.sql
-- Lưu ý chuẩn kế toán: Mọi thống kê tiền tệ đều tách riêng VND và USD
-- ============================================================================

USE bank_db;

-- Câu 31: Kiểm tra sai lệch tổng số dư giữa bảng ACCOUNT và tổng sổ cái qua View hệ thống
-- Tác dụng thực tế: Kiểm toán viên chạy view v_balance_mismatch mỗi cuối ngày; hệ thống đạt chuẩn toàn vẹn dữ liệu phải luôn trả về 0 dòng sai lệch.
SELECT *
FROM v_balance_mismatch;

-- Câu 32: Kiểm tra công thức kế toán trên từng dòng sổ cái (tăng với CREDIT/DEPOSIT, giảm với DEBIT/WITHDRAW)
-- Tác dụng thực tế: Phát hiện ngay nếu có dữ liệu nào bị chèn hoặc sửa trái phép phá vỡ quy tắc cộng trừ số dư (hệ thống chuẩn phải trả về 0 dòng).
SELECT
    bh.account_number,
    bh.entry_no,
    bh.entry_type,
    bh.balance_before,
    bh.change_amount,
    bh.balance_after,
    CASE
        WHEN bh.entry_type IN ('CREDIT', 'DEPOSIT') THEN bh.balance_before + bh.change_amount
        ELSE bh.balance_before - bh.change_amount
    END AS gia_tri_dung
FROM BALANCE_HISTORY bh
WHERE (
    CASE
        WHEN bh.entry_type IN ('CREDIT', 'DEPOSIT') THEN bh.balance_before + bh.change_amount
        ELSE bh.balance_before - bh.change_amount
    END
) <> bh.balance_after;

-- Câu 33: Kiểm tra tính liên tục chuỗi số dư giữa hai bút toán kế tiếp nhau
-- Tác dụng thực tế: Đảm bảo balance_before của bút toán sau luôn bằng đúng balance_after của bút toán liền trước (hệ thống chuẩn phải trả về 0 dòng).
WITH ledger_chain AS (
    SELECT
        bh.account_number,
        bh.entry_no,
        bh.balance_before,
        bh.balance_after,
        LAG(bh.balance_after) OVER (
            PARTITION BY bh.account_number
            ORDER BY bh.entry_no
        ) AS balance_after_truoc
    FROM BALANCE_HISTORY bh
)
SELECT
    account_number,
    entry_no,
    balance_after_truoc,
    balance_before
FROM ledger_chain
WHERE balance_after_truoc IS NOT NULL
  AND balance_after_truoc <> balance_before;

-- Câu 34: Kiểm tra tính liên tục của số thứ tự bút toán entry_no (không nhảy cóc, bắt đầu từ 1)
-- Tác dụng thực tế: Xác minh không có bút toán nào bị xóa âm thầm khỏi giữa chuỗi lịch sử giao dịch (hệ thống chuẩn phải trả về 0 dòng).
SELECT
    bh.account_number,
    COUNT(*) AS tong_so_dong,
    MIN(bh.entry_no) AS entry_nho_nhat,
    MAX(bh.entry_no) AS entry_lon_nhat
FROM BALANCE_HISTORY bh
GROUP BY bh.account_number
HAVING MIN(bh.entry_no) <> 1
    OR MAX(bh.entry_no) <> COUNT(*);

-- Câu 35: Đối soát ghi sổ kép cho mọi giao dịch TRANSFER thành công (Double-entry check)
-- Tác dụng thực tế: Kiểm toán viên xác minh mỗi lệnh chuyển tiền SUCCESS luôn sinh ra đúng 2 bút toán (1 DEBIT trừ tiền, 1 CREDIT cộng tiền) có tổng đại số bằng 0; bất kỳ sai lệch nào đều hiện ở đây.
SELECT
    t.transfer_id,
    t.from_account,
    t.to_account,
    t.amount,
    COUNT(bh.entry_no) AS so_but_toan_lien_quan,
    SUM(CASE WHEN bh.entry_type = 'DEBIT' THEN 1 ELSE 0 END) AS so_but_toan_chi,
    SUM(CASE WHEN bh.entry_type = 'CREDIT' THEN 1 ELSE 0 END) AS so_but_toan_thu,
    COALESCE(SUM(
        CASE
            WHEN bh.entry_type = 'CREDIT' THEN bh.change_amount
            WHEN bh.entry_type = 'DEBIT' THEN -bh.change_amount
            ELSE 0
        END
    ), 0) AS tong_can_bang_so_cai
FROM TRANSFER t
LEFT JOIN BALANCE_HISTORY bh ON bh.transfer_id = t.transfer_id
WHERE t.status = 'SUCCESS'
GROUP BY t.transfer_id, t.from_account, t.to_account, t.amount
HAVING COUNT(bh.entry_no) <> 2
    OR SUM(CASE WHEN bh.entry_type = 'DEBIT' THEN 1 ELSE 0 END) <> 1
    OR SUM(CASE WHEN bh.entry_type = 'CREDIT' THEN 1 ELSE 0 END) <> 1
    OR COALESCE(SUM(
        CASE
            WHEN bh.entry_type = 'CREDIT' THEN bh.change_amount
            WHEN bh.entry_type = 'DEBIT' THEN -bh.change_amount
            ELSE 0
        END
    ), 0) <> 0;

-- Câu 36: Kiểm tra giao dịch FAILED có bị ghi nhầm vào sổ cái BALANCE_HISTORY hay không
-- Tác dụng thực tế: Đảm bảo quy tắc BR4/BR5 — giao dịch thất bại chỉ lưu dấu vết ở bảng TRANSFER làm bằng chứng, tuyệt đối không làm biến động sổ cái (phải trả về 0 dòng).
SELECT
    t.transfer_id,
    t.status,
    bh.account_number,
    bh.entry_no,
    bh.change_amount
FROM TRANSFER t
JOIN BALANCE_HISTORY bh ON bh.transfer_id = t.transfer_id
WHERE t.status = 'FAILED';

-- Câu 37: Nhật ký phân tích nguyên nhân các giao dịch chuyển tiền thất bại (FAILED)
-- Tác dụng thực tế: Bộ phận hỗ trợ khách hàng và kiểm toán rà soát lý do thất bại (không đủ số dư, tài khoản đóng băng/đã đóng, lệch tiền tệ) để tư vấn khách hàng hoặc chặn gian lận.
SELECT
    t.transfer_id,
    t.created_at,
    t.from_account,
    uf.full_name AS nguoi_gui,
    af.status AS trang_thai_tk_gui,
    af.balance AS so_du_hien_tai_gui,
    t.to_account,
    at_acc.status AS trang_thai_tk_nhan,
    af.currency_code AS tien_te_gui,
    at_acc.currency_code AS tien_te_nhan,
    t.amount AS so_tien_yeu_cau,
    t.description AS ly_do_that_bai
FROM TRANSFER t
JOIN ACCOUNT af ON af.account_number = t.from_account
JOIN APP_USER uf ON uf.user_id = af.user_id
JOIN ACCOUNT at_acc ON at_acc.account_number = t.to_account
WHERE t.status = 'FAILED'
ORDER BY t.created_at DESC;

-- Câu 38: Phát hiện tài khoản có nhiều giao dịch thất bại (từ 2 lần FAILED trở lên)
-- Tác dụng thực tế: Cảnh báo sớm các tài khoản liên tục thử chuyển tiền khi không đủ điều kiện (dấu hiệu nhầm lẫn liên tiếp hoặc kịch bản thử dò giới hạn tài khoản).
SELECT
    t.from_account,
    u.full_name AS chu_tai_khoan,
    a.currency_code,
    a.status AS trang_thai_tai_khoan,
    COUNT(*) AS so_lenh_that_bai,
    GROUP_CONCAT(t.description ORDER BY t.created_at SEPARATOR ' | ') AS danh_sach_ly_do
FROM TRANSFER t
JOIN ACCOUNT a ON a.account_number = t.from_account
JOIN APP_USER u ON u.user_id = a.user_id
WHERE t.status = 'FAILED'
GROUP BY t.from_account, u.full_name, a.currency_code, a.status
HAVING COUNT(*) >= 2
ORDER BY so_lenh_that_bai DESC;

-- Câu 39: Kiểm tra toàn vẹn ngoại tệ — phát hiện lệnh chuyển tiền thành công khác loại tiền (BR5)
-- Tác dụng thực tế: Kiểm toán viên kiểm chứng ràng buộc nghiệp vụ BR5 trên dữ liệu lịch sử; hệ thống an toàn phải trả về 0 dòng giao dịch SUCCESS lệch tiền tệ.
SELECT
    t.transfer_id,
    t.from_account,
    af.currency_code AS tien_te_gui,
    t.to_account,
    at_acc.currency_code AS tien_te_nhan,
    t.amount,
    t.status
FROM TRANSFER t
JOIN ACCOUNT af ON af.account_number = t.from_account
JOIN ACCOUNT at_acc ON at_acc.account_number = t.to_account
WHERE t.status = 'SUCCESS'
  AND af.currency_code <> at_acc.currency_code;

-- Câu 40: Phát hiện các lệnh chuyển tiền đi liên tiếp từ cùng tài khoản trong vòng 60 phút
-- Tác dụng thực tế: Bộ phận chống gian lận (Fraud Detection) rà soát hành vi chia nhỏ giao dịch hoặc bấm chuyển liên tiếp trong thời gian ngắn để kiểm tra bất thường.
WITH consecutive_out AS (
    SELECT
        t.transfer_id,
        t.from_account,
        t.to_account,
        t.amount,
        t.status,
        t.created_at,
        LAG(t.transfer_id) OVER (
            PARTITION BY t.from_account
            ORDER BY t.created_at, t.transfer_id
        ) AS lenh_truoc_id,
        LAG(t.created_at) OVER (
            PARTITION BY t.from_account
            ORDER BY t.created_at, t.transfer_id
        ) AS thoi_diem_truoc
    FROM TRANSFER t
)
SELECT
    co.from_account,
    u.full_name,
    a.currency_code,
    co.lenh_truoc_id,
    co.transfer_id AS lenh_hien_tai_id,
    co.thoi_diem_truoc,
    co.created_at AS thoi_diem_hien_tai,
    TIMESTAMPDIFF(MINUTE, co.thoi_diem_truoc, co.created_at) AS cach_nhau_phut,
    co.amount,
    co.status
FROM consecutive_out co
JOIN ACCOUNT a ON a.account_number = co.from_account
JOIN APP_USER u ON u.user_id = a.user_id
WHERE co.thoi_diem_truoc IS NOT NULL
  AND TIMESTAMPDIFF(MINUTE, co.thoi_diem_truoc, co.created_at) <= 60
ORDER BY co.from_account, co.created_at;
