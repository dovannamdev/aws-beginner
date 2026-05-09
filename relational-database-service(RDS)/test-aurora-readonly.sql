-- =============================================================
-- Lab2 Aurora: Test Read-Only trên Reader Endpoint
-- Kết nối MySQL Workbench tới READER ENDPOINT rồi chạy file này
-- =============================================================

-- ✅ CÁC LỆNH NÀY SẼ HOẠT ĐỘNG (READ)
USE company;

-- Đọc tất cả employees
SELECT * FROM employees;

-- Đếm tổng
SELECT COUNT(*) as total_employees FROM employees;

-- Lọc theo department
SELECT name, department, salary
FROM employees
WHERE department = 'Engineering';

-- Thống kê
SELECT department,
       COUNT(*) as headcount,
       MIN(salary) as min_salary,
       MAX(salary) as max_salary,
       AVG(salary) as avg_salary
FROM employees
GROUP BY department;

-- Tìm lương cao nhất
SELECT name, salary FROM employees ORDER BY salary DESC LIMIT 1;


-- ❌ CÁC LỆNH NÀY SẼ BỊ LỖI (WRITE → Read Only)
-- Bỏ comment từng dòng để test, mỗi dòng sẽ báo lỗi:
-- Error Code: 1290. The MySQL server is running with the --read-only option

-- INSERT INTO employees (name, department, address, salary)
-- VALUES ('Test User', 'Test', 'Test Address', 1000000);

-- UPDATE employees SET salary = 99999999 WHERE id = 1;

-- DELETE FROM employees WHERE id = 1;

-- CREATE TABLE test_write (id INT);

-- DROP TABLE employees;
