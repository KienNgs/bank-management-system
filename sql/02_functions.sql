-- Thứ tự chạy: chạy sau 01_schema.sql và 06_seed.sql.
-- Các hàm kiểm tra phân quyền RBAC và quyền sở hữu tài khoản.

USE bank_db;

DELIMITER $$

-- 1) Kiểm tra người dùng có được cấp quyền (resource, action) thông qua USER_ROLE -> ROLE_PERMISSION -> PERMISSION hay không
DROP FUNCTION IF EXISTS fn_has_permission$$
CREATE FUNCTION fn_has_permission(
    p_user_id  INT,
    p_resource VARCHAR(30),
    p_action   VARCHAR(30)
)
RETURNS TINYINT(1)
READS SQL DATA
BEGIN
    RETURN IF(
        EXISTS (
            SELECT 1
            FROM USER_ROLE ur
            INNER JOIN ROLE_PERMISSION rp ON ur.role_id = rp.role_id
            INNER JOIN PERMISSION p ON rp.permission_id = p.permission_id
            WHERE ur.user_id = p_user_id
              AND p.resource = p_resource
              AND p.action = p_action
        ),
        1,
        0
    );
END$$

-- 2) Kiểm tra người dùng có sở hữu tài khoản p_account_number hay không
DROP FUNCTION IF EXISTS fn_owns_account$$
CREATE FUNCTION fn_owns_account(
    p_user_id        INT,
    p_account_number VARCHAR(20)
)
RETURNS TINYINT(1)
READS SQL DATA
BEGIN
    RETURN IF(
        EXISTS (
            SELECT 1
            FROM ACCOUNT a
            WHERE a.account_number = p_account_number
              AND a.user_id = p_user_id
        ),
        1,
        0
    );
END$$

DELIMITER ;
