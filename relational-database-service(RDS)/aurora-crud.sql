-- =============================================================
-- Lab2 Aurora: Test CRUD trên Cluster Endpoint (Writer)
-- Kết nối MySQL Workbench tới CLUSTER ENDPOINT rồi chạy file này
-- =============================================================

-- Sử dụng database đã tạo sẵn
USE company;

-- ===== CREATE =====
-- Tạo bảng employees
CREATE TABLE employees (
    id INT NOT NULL PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL,
    department VARCHAR(100) NOT NULL,
    address VARCHAR(255) NOT NULL,
    salary INT(10) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Insert dữ liệu mẫu
INSERT INTO employees (name, department, address, salary)
VALUES
('Linh', 'Engineering', 'Quan 12, TPHCM', 15000000),
('Chien', 'Marketing', 'Quan 1, TPHCM', 12000000),
('Thong', 'Engineering', 'Quan 9, TPHCM', 20000000),
('Hai Huy', 'Sales', 'Quan 7, TPHCM', 10000000),
('Minh', 'Engineering', 'Quan 2, TPHCM', 18000000);

-- ===== READ =====
-- Đọc tất cả
SELECT * FROM employees;

-- Đọc theo điều kiện
SELECT name, department, salary
FROM employees
WHERE department = 'Engineering'
ORDER BY salary DESC;

-- Aggregate
SELECT department, COUNT(*) as headcount, AVG(salary) as avg_salary
FROM employees
GROUP BY department;

-- ===== UPDATE =====
-- Tăng lương cho Thong
UPDATE employees SET salary = 25000000 WHERE id = 3;

-- Verify update
SELECT * FROM employees WHERE id = 3;

-- ===== DELETE =====
-- Xoá nhân viên
DELETE FROM employees WHERE id = 4;

-- Verify delete
SELECT * FROM employees;

-- ===== VERIFY FINAL STATE =====
SELECT '--- Kết quả cuối cùng ---' as info;
SELECT COUNT(*) as total_employees FROM employees;
SELECT * FROM employees ORDER BY id;
