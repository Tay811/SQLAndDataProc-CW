/* =========================================
   3.1 OLTP QUERIES
   ========================================= */
   
USE fitness_club_oltp;

/* Query 1: Revenue by Membership Plan */

SELECT
    mp.plan_name,
    SUM(p.amount) AS total_revenue
FROM payments p
JOIN member_memberships mm
    ON p.member_membership_id = mm.member_membership_id
JOIN membership_plans mp
    ON mm.plan_id = mp.plan_id
WHERE p.payment_status = 'Paid'
GROUP BY mp.plan_name
ORDER BY total_revenue DESC;


/* Query 2: Most Popular Trainers */

SELECT
    CONCAT(t.first_name, ' ', t.last_name) AS trainer_name,
    COUNT(*) AS attendance_count
FROM attendance a
JOIN class_schedule cs
    ON a.schedule_id = cs.schedule_id
JOIN trainers t
    ON cs.trainer_id = t.trainer_id
GROUP BY trainer_name
ORDER BY attendance_count DESC;


/* Query 3: Attendance by Branch */

SELECT
    cb.branch_name,
    COUNT(*) AS attendance_count
FROM attendance a
JOIN class_schedule cs
    ON a.schedule_id = cs.schedule_id
JOIN rooms r
    ON cs.room_id = r.room_id
JOIN club_branches cb
    ON r.branch_id = cb.branch_id
GROUP BY cb.branch_name
ORDER BY attendance_count DESC;


/* =========================================
   3.2 OLAP QUERIES
   ========================================= */
   
USE fitness_club_olap;

/* Query 4: Revenue by Branch */

SELECT
    b.branch_name,
    SUM(fr.payment_amount) AS total_revenue
FROM fact_revenue fr
JOIN dim_branch b
    ON fr.branch_key = b.branch_key
GROUP BY b.branch_name
ORDER BY total_revenue DESC;


/* Query 5: Attendance by Trainer */

SELECT
    t.trainer_name,
    SUM(fa.attendance_count) AS total_attendance
FROM fact_attendance fa
JOIN dim_trainer t
    ON fa.trainer_key = t.trainer_key
GROUP BY t.trainer_name
ORDER BY total_attendance DESC;


/* Query 6: Annual Revenue Trend */

SELECT
    d.year,
    SUM(fr.payment_amount) AS revenue
FROM fact_revenue fr
JOIN dim_date d
    ON fr.date_key = d.date_key
GROUP BY d.year
ORDER BY d.year;