USE fitness_club_olap;

SET FOREIGN_KEY_CHECKS = 0;

TRUNCATE TABLE fact_revenue;
TRUNCATE TABLE fact_attendance;
TRUNCATE TABLE bridge_trainer_class;

TRUNCATE TABLE dim_date;
TRUNCATE TABLE dim_room;
TRUNCATE TABLE dim_class;
TRUNCATE TABLE dim_trainer;
TRUNCATE TABLE dim_branch;
TRUNCATE TABLE dim_membership_plan;
TRUNCATE TABLE dim_member;

SET FOREIGN_KEY_CHECKS = 1;

-- 1. Load dim_member with SCD Type 2 initial records
INSERT INTO dim_member (
    member_id, first_name, last_name, gender, city,
    registration_date, start_date, end_date, is_current
)
SELECT
    m.member_id,
    m.first_name,
    m.last_name,
    m.gender,
    m.city,
    m.registration_date,
    m.registration_date AS start_date,
    NULL AS end_date,
    TRUE AS is_current
FROM fitness_club_oltp.members m
WHERE NOT EXISTS (
    SELECT 1
    FROM dim_member dm
    WHERE dm.member_id = m.member_id
      AND dm.is_current = TRUE
);

-- 2. Load dim_membership_plan
INSERT INTO dim_membership_plan (
    plan_id, plan_name, duration_months, access_level
)
SELECT
    mp.plan_id,
    mp.plan_name,
    mp.duration_months,
    mp.access_level
FROM fitness_club_oltp.membership_plans mp
WHERE NOT EXISTS (
    SELECT 1
    FROM dim_membership_plan dmp
    WHERE dmp.plan_id = mp.plan_id
);

-- 3. Load dim_branch
INSERT INTO dim_branch (
    branch_id, branch_name, city
)
SELECT
    b.branch_id,
    b.branch_name,
    b.city
FROM fitness_club_oltp.club_branches b
WHERE NOT EXISTS (
    SELECT 1
    FROM dim_branch db
    WHERE db.branch_id = b.branch_id
);

-- 4. Load dim_room
INSERT INTO dim_room (
    room_id, branch_key, room_name, capacity
)
SELECT
    r.room_id,
    db.branch_key,
    r.room_name,
    r.capacity
FROM fitness_club_oltp.rooms r
JOIN dim_branch db
    ON db.branch_id = r.branch_id
WHERE NOT EXISTS (
    SELECT 1
    FROM dim_room dr
    WHERE dr.room_id = r.room_id
);

-- 5. Load dim_trainer
INSERT INTO dim_trainer (
    trainer_id, trainer_name, specialization
)
SELECT
    t.trainer_id,
    CONCAT(t.first_name, ' ', t.last_name),
    t.specialization
FROM fitness_club_oltp.trainers t
WHERE NOT EXISTS (
    SELECT 1
    FROM dim_trainer dt
    WHERE dt.trainer_id = t.trainer_id
);

-- 6. Load dim_class
INSERT INTO dim_class (
    class_id, class_name, class_type, difficulty_level, duration_minutes
)
SELECT
    fc.class_id,
    fc.class_name,
    fc.class_type,
    fc.difficulty_level,
    fc.duration_minutes
FROM fitness_club_oltp.fitness_classes fc
WHERE NOT EXISTS (
    SELECT 1
    FROM dim_class dc
    WHERE dc.class_id = fc.class_id
);

-- 7. Load full dim_date from 2021 to 2026
SET SESSION cte_max_recursion_depth = 3000;

INSERT INTO dim_date (
    date_key, full_date, day, month, quarter, year, weekday_name
)
WITH RECURSIVE dates AS (
    SELECT DATE('2021-01-01') AS full_date

    UNION ALL

    SELECT DATE_ADD(full_date, INTERVAL 1 DAY)
    FROM dates
    WHERE full_date < '2026-12-31'
)
SELECT
    CAST(DATE_FORMAT(full_date, '%Y%m%d') AS UNSIGNED) AS date_key,
    full_date,
    DAY(full_date) AS day,
    MONTH(full_date) AS month,
    QUARTER(full_date) AS quarter,
    YEAR(full_date) AS year,
    DAYNAME(full_date) AS weekday_name
FROM dates d
WHERE NOT EXISTS (
    SELECT 1
    FROM dim_date dd
    WHERE dd.full_date = d.full_date
);

-- 8. Load bridge_trainer_class
INSERT IGNORE INTO bridge_trainer_class (
    trainer_key, class_key
)
SELECT DISTINCT
    dt.trainer_key,
    dc.class_key
FROM fitness_club_oltp.class_schedule cs
JOIN dim_trainer dt
    ON dt.trainer_id = cs.trainer_id
JOIN dim_class dc
    ON dc.class_id = cs.class_id;

-- 9. Load fact_attendance
INSERT INTO fact_attendance (
    date_key, member_key, trainer_key, class_key,
    branch_key, room_key, attendance_count
)
SELECT
    dd.date_key,
    dm.member_key,
    dt.trainer_key,
    dc.class_key,
    db.branch_key,
    dr.room_key,
    COUNT(*) AS attendance_count
FROM fitness_club_oltp.attendance a
JOIN fitness_club_oltp.class_schedule cs
    ON a.schedule_id = cs.schedule_id
JOIN fitness_club_oltp.rooms r
    ON cs.room_id = r.room_id
JOIN dim_date dd
    ON dd.full_date = DATE(cs.start_datetime)
JOIN dim_member dm
    ON dm.member_id = a.member_id
   AND dm.is_current = TRUE
JOIN dim_trainer dt
    ON dt.trainer_id = cs.trainer_id
JOIN dim_class dc
    ON dc.class_id = cs.class_id
JOIN dim_branch db
    ON db.branch_id = r.branch_id
JOIN dim_room dr
    ON dr.room_id = r.room_id
WHERE a.attendance_status = 'Present'
GROUP BY
    dd.date_key,
    dm.member_key,
    dt.trainer_key,
    dc.class_key,
    db.branch_key,
    dr.room_key;

-- 10. Load fact_revenue
INSERT INTO fact_revenue (
    date_key, member_key, plan_key, branch_key,
    payment_amount, payment_count
)
SELECT
    dd.date_key,
    dm.member_key,
    dmp.plan_key,
    db.branch_key,
    SUM(p.amount) AS payment_amount,
    COUNT(*) AS payment_count
FROM fitness_club_oltp.payments p
JOIN fitness_club_oltp.member_memberships mm
    ON p.member_membership_id = mm.member_membership_id
JOIN fitness_club_oltp.members m
    ON mm.member_id = m.member_id
JOIN dim_date dd
    ON dd.full_date = p.payment_date
JOIN dim_member dm
    ON dm.member_id = m.member_id
   AND dm.is_current = TRUE
JOIN dim_membership_plan dmp
    ON dmp.plan_id = mm.plan_id
JOIN dim_branch db
    ON db.city = m.city
WHERE p.payment_status = 'Paid'

GROUP BY
    dd.date_key,
    dm.member_key,
    dmp.plan_key,
    db.branch_key;