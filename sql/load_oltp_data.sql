USE fitness_club_oltp;

SET FOREIGN_KEY_CHECKS = 0;

TRUNCATE TABLE payments;
TRUNCATE TABLE attendance;
TRUNCATE TABLE class_schedule;
TRUNCATE TABLE member_memberships;

SET FOREIGN_KEY_CHECKS = 1;

-- 1. Generate memberships from 2021 to 2026
INSERT INTO member_memberships (member_id, plan_id, start_date, end_date, status)
WITH membership_numbers AS (
    SELECT 1 AS membership_no
    UNION ALL SELECT 2
    UNION ALL SELECT 3
    UNION ALL SELECT 4
    UNION ALL SELECT 5
    UNION ALL SELECT 6
),
generated_memberships AS (
    SELECT
        m.member_id,

        CASE
            WHEN (m.member_id + mn.membership_no) % 10 IN (0, 1) THEN 4
            WHEN (m.member_id + mn.membership_no) % 10 IN (2, 3, 4) THEN 3
            WHEN (m.member_id + mn.membership_no) % 10 IN (5, 6, 7) THEN 5
            ELSE 2
        END AS plan_id,

        DATE_ADD(
            DATE_ADD('2021-01-01', INTERVAL (m.member_id % 12) MONTH),
            INTERVAL ((mn.membership_no - 1) * 13 + ((m.member_id + mn.membership_no) % 4)) MONTH
        ) AS start_date

    FROM members m
    JOIN membership_numbers mn
        ON mn.membership_no <=
            CASE
                WHEN m.member_id % 10 IN (0, 1, 2) THEN 6
                WHEN m.member_id % 10 IN (3, 4, 5) THEN 4
                WHEN m.member_id % 10 IN (6, 7) THEN 2
                ELSE 1
            END
)
SELECT
    gm.member_id,
    gm.plan_id,
    gm.start_date,
    DATE_ADD(gm.start_date, INTERVAL mp.duration_months MONTH) AS end_date,
    CASE
        WHEN DATE_ADD(gm.start_date, INTERVAL mp.duration_months MONTH) >= '2026-06-08'
        THEN 'Active'
        ELSE 'Expired'
    END AS status
FROM generated_memberships gm
JOIN membership_plans mp
    ON mp.plan_id = gm.plan_id
WHERE gm.start_date BETWEEN '2021-01-01' AND '2026-12-31';

-- 2. Calendar for schedule
SET SESSION cte_max_recursion_depth = 3000;

DROP TEMPORARY TABLE IF EXISTS temp_dates;

CREATE TEMPORARY TABLE temp_dates AS
WITH RECURSIVE dates AS (
    SELECT DATE('2021-01-01') AS full_date

    UNION ALL

    SELECT DATE_ADD(full_date, INTERVAL 1 DAY)
    FROM dates
    WHERE full_date < '2026-12-31'
)
SELECT full_date
FROM dates;

-- 3. Generate realistic class schedule with trainers assigned to branches
INSERT INTO class_schedule (class_id, trainer_id, room_id, start_datetime, end_datetime)
WITH slots AS (
    SELECT 1 AS slot_id, '07:00:00' AS start_time
    UNION ALL SELECT 2, '09:00:00'
    UNION ALL SELECT 3, '12:00:00'
    UNION ALL SELECT 4, '17:00:00'
    UNION ALL SELECT 5, '19:00:00'
    UNION ALL SELECT 6, '20:30:00'
),
schedule_base AS (
    SELECT
        d.full_date,
        s.slot_id,
        s.start_time,

        CASE
            WHEN MONTH(d.full_date) IN (1, 2, 5, 6, 9, 10) THEN 1
            WHEN MONTH(d.full_date) IN (3, 4, 11) THEN 2
            ELSE 3
        END AS seasonal_factor,

        ((DAYOFYEAR(d.full_date) + s.slot_id) % 5) + 1 AS branch_id

    FROM temp_dates d
    CROSS JOIN slots s
    WHERE d.full_date NOT IN (
        '2021-01-01', '2021-12-24', '2021-12-25', '2021-12-26', '2021-12-31',
        '2022-01-01', '2022-12-24', '2022-12-25', '2022-12-26', '2022-12-31',
        '2023-01-01', '2023-12-24', '2023-12-25', '2023-12-26', '2023-12-31',
        '2024-01-01', '2024-12-24', '2024-12-25', '2024-12-26', '2024-12-31',
        '2025-01-01', '2025-12-24', '2025-12-25', '2025-12-26', '2025-12-31',
        '2026-01-01', '2026-12-24', '2026-12-25', '2026-12-26', '2026-12-31'
    )
),
schedule_with_ids AS (
    SELECT
        sb.full_date,
        sb.slot_id,
        sb.start_time,
        sb.seasonal_factor,
        sb.branch_id,

        ((DAYOFYEAR(sb.full_date) + sb.slot_id * 3) % (SELECT COUNT(*) FROM fitness_classes)) + 1 AS class_id,

        CASE sb.branch_id
            WHEN 1 THEN ((DAYOFYEAR(sb.full_date) + sb.slot_id) % 3) + 1
            WHEN 2 THEN ((DAYOFYEAR(sb.full_date) + sb.slot_id) % 3) + 4
            WHEN 3 THEN ((DAYOFYEAR(sb.full_date) + sb.slot_id) % 3) + 7
            WHEN 4 THEN ((DAYOFYEAR(sb.full_date) + sb.slot_id) % 3) + 10
            WHEN 5 THEN ((DAYOFYEAR(sb.full_date) + sb.slot_id) % 3) + 13
        END AS trainer_id,

        (
            SELECT r.room_id
            FROM rooms r
            WHERE r.branch_id = sb.branch_id
            ORDER BY r.room_id
            LIMIT 1
        ) AS room_id

    FROM schedule_base sb
)
SELECT
    swi.class_id,
    swi.trainer_id,
    swi.room_id,

    TIMESTAMP(swi.full_date, swi.start_time) AS start_datetime,

    DATE_ADD(
        TIMESTAMP(swi.full_date, swi.start_time),
        INTERVAL fc.duration_minutes MINUTE
    ) AS end_datetime

FROM schedule_with_ids swi
JOIN fitness_classes fc
    ON fc.class_id = swi.class_id
WHERE
    (
        DAYOFWEEK(swi.full_date) BETWEEN 2 AND 6
        OR swi.slot_id IN (2, 4, 5)
    )
    AND NOT (
        swi.seasonal_factor = 3
        AND swi.slot_id IN (1, 6)
    )
    AND NOT (
        swi.seasonal_factor = 2
        AND swi.slot_id = 6
        AND DAYOFWEEK(swi.full_date) IN (1, 7)
    );

-- 4. Generate realistic attendance
INSERT IGNORE INTO attendance (
    member_id,
    schedule_id,
    attendance_status,
    check_in_time
)
SELECT
    m.member_id,
    cs.schedule_id,

    CASE
        WHEN MOD((m.member_id * 19 + cs.schedule_id * 23), 100) < 88
        THEN 'Present'
        ELSE 'Absent'
    END AS attendance_status,

    CASE
        WHEN MOD((m.member_id * 19 + cs.schedule_id * 23), 100) < 88
        THEN DATE_ADD(
            cs.start_datetime,
            INTERVAL (m.member_id % 12) MINUTE
        )
        ELSE NULL
    END AS check_in_time

FROM class_schedule cs
JOIN members m
    ON EXISTS (
        SELECT 1
        FROM member_memberships mm
        WHERE mm.member_id = m.member_id
          AND cs.start_datetime BETWEEN mm.start_date AND mm.end_date
    )
WHERE
    MOD((m.member_id * 17 + cs.schedule_id * 13), 100) <
    (
        22

        + CASE
            WHEN MONTH(cs.start_datetime) IN (1, 2) THEN 18
            WHEN MONTH(cs.start_datetime) IN (4, 5, 6) THEN 16
            WHEN MONTH(cs.start_datetime) IN (7, 8) THEN -10
            WHEN MONTH(cs.start_datetime) = 12 THEN -12
            ELSE 0
          END

        + CASE
            WHEN DAYOFWEEK(cs.start_datetime) BETWEEN 2 AND 6 THEN 8
            ELSE -5
          END

        + CASE
            WHEN HOUR(cs.start_datetime) IN (17, 19, 20) THEN 10
            WHEN HOUR(cs.start_datetime) IN (7, 9) THEN 3
            ELSE 0
          END

        + CASE
            WHEN cs.class_id IN (3, 4, 7) THEN 14
            WHEN cs.class_id IN (1, 2, 5, 6) THEN 8
            ELSE 0
          END

        + CASE
            WHEN cs.trainer_id IN (1, 3, 5, 7) THEN 12
            WHEN cs.trainer_id IN (2, 4, 6) THEN 6
            ELSE -2
          END
    );

-- 5. Generate payments based on purchased memberships
INSERT INTO payments (
    member_membership_id,
    payment_date,
    amount,
    payment_method,
    payment_status
)
SELECT
    mm.member_membership_id,

    GREATEST(
        DATE_SUB(
            mm.start_date,
            INTERVAL
                CASE
                    WHEN mm.member_membership_id % 5 = 0 THEN 3
                    WHEN mm.member_membership_id % 7 = 0 THEN 1
                    ELSE 0
                END DAY
        ),
        '2021-01-01'
    ) AS payment_date,

    ROUND(
        mp.price *
        CASE
            WHEN MONTH(mm.start_date) IN (1, 2) THEN 0.95
            WHEN MONTH(mm.start_date) IN (4, 5, 6) THEN 1.00
            WHEN MONTH(mm.start_date) IN (7, 8) THEN 0.85
            WHEN MONTH(mm.start_date) = 12 THEN 0.90
            ELSE 1.00
        END,
        2
    ) AS amount,

    CASE
        WHEN mm.member_membership_id % 3 = 0 THEN 'Card'
        WHEN mm.member_membership_id % 3 = 1 THEN 'Cash'
        ELSE 'Bank Transfer'
    END AS payment_method,

    'Paid' AS payment_status

FROM member_memberships mm
JOIN membership_plans mp
    ON mm.plan_id = mp.plan_id;

-- Check result
SELECT COUNT(*) AS member_memberships_count FROM member_memberships;
SELECT COUNT(*) AS class_schedule_count FROM class_schedule;
SELECT COUNT(*) AS attendance_count FROM attendance;
SELECT COUNT(*) AS payments_count FROM payments;

-- Additional checks for Power BI quality
SELECT YEAR(start_date) AS year, COUNT(*) AS memberships_sold
FROM member_memberships
GROUP BY YEAR(start_date)
ORDER BY year;

SELECT YEAR(payment_date) AS year, ROUND(SUM(amount), 2) AS revenue
FROM payments
GROUP BY YEAR(payment_date)
ORDER BY year;

SELECT 
    YEAR(cs.start_datetime) AS year,
    MONTH(cs.start_datetime) AS month,
    COUNT(*) AS attendance_records
FROM attendance a
JOIN class_schedule cs
    ON a.schedule_id = cs.schedule_id
WHERE a.attendance_status = 'Present'
GROUP BY YEAR(cs.start_datetime), MONTH(cs.start_datetime)
ORDER BY year, month;