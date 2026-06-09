CREATE DATABASE IF NOT EXISTS fitness_club_olap;
USE fitness_club_olap;

CREATE TABLE dim_member (
    member_key INT AUTO_INCREMENT PRIMARY KEY,
    member_id INT NOT NULL,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    gender VARCHAR(20),
    city VARCHAR(100),
    registration_date DATE,
    start_date DATE NOT NULL,
    end_date DATE,
    is_current BOOLEAN NOT NULL
);

CREATE TABLE dim_membership_plan (
    plan_key INT AUTO_INCREMENT PRIMARY KEY,
    plan_id INT NOT NULL,
    plan_name VARCHAR(100) NOT NULL,
    duration_months INT NOT NULL,
    access_level VARCHAR(50)
);

CREATE TABLE dim_branch (
    branch_key INT AUTO_INCREMENT PRIMARY KEY,
    branch_id INT NOT NULL,
    branch_name VARCHAR(100) NOT NULL,
    city VARCHAR(100) NOT NULL
);

CREATE TABLE dim_room (
    room_key INT AUTO_INCREMENT PRIMARY KEY,
    room_id INT NOT NULL,
    branch_key INT NOT NULL,
    room_name VARCHAR(100) NOT NULL,
    capacity INT NOT NULL,
    CONSTRAINT fk_dim_room_branch
        FOREIGN KEY (branch_key)
        REFERENCES dim_branch(branch_key)
);

CREATE TABLE dim_trainer (
    trainer_key INT AUTO_INCREMENT PRIMARY KEY,
    trainer_id INT NOT NULL,
    trainer_name VARCHAR(201) NOT NULL,
    specialization VARCHAR(100)
);

CREATE TABLE dim_class (
    class_key INT AUTO_INCREMENT PRIMARY KEY,
    class_id INT NOT NULL,
    class_name VARCHAR(100) NOT NULL,
    class_type VARCHAR(100),
    difficulty_level VARCHAR(50),
    duration_minutes INT NOT NULL
);

CREATE TABLE dim_date (
    date_key INT PRIMARY KEY,
    full_date DATE NOT NULL,
    day INT NOT NULL,
    month INT NOT NULL,
    quarter INT NOT NULL,
    year INT NOT NULL,
    weekday_name VARCHAR(20) NOT NULL
);

CREATE TABLE bridge_trainer_class (
    trainer_key INT NOT NULL,
    class_key INT NOT NULL,
    PRIMARY KEY (trainer_key, class_key),
    CONSTRAINT fk_bridge_trainer
        FOREIGN KEY (trainer_key)
        REFERENCES dim_trainer(trainer_key),
    CONSTRAINT fk_bridge_class
        FOREIGN KEY (class_key)
        REFERENCES dim_class(class_key)
);

CREATE TABLE fact_attendance (
    attendance_fact_id INT AUTO_INCREMENT PRIMARY KEY,
    date_key INT NOT NULL,
    member_key INT NOT NULL,
    trainer_key INT NOT NULL,
    class_key INT NOT NULL,
    branch_key INT NOT NULL,
    room_key INT NOT NULL,
    attendance_count INT NOT NULL,
    CONSTRAINT fk_fact_attendance_date
        FOREIGN KEY (date_key)
        REFERENCES dim_date(date_key),
    CONSTRAINT fk_fact_attendance_member
        FOREIGN KEY (member_key)
        REFERENCES dim_member(member_key),
    CONSTRAINT fk_fact_attendance_trainer
        FOREIGN KEY (trainer_key)
        REFERENCES dim_trainer(trainer_key),
    CONSTRAINT fk_fact_attendance_class
        FOREIGN KEY (class_key)
        REFERENCES dim_class(class_key),
    CONSTRAINT fk_fact_attendance_branch
        FOREIGN KEY (branch_key)
        REFERENCES dim_branch(branch_key),
    CONSTRAINT fk_fact_attendance_room
        FOREIGN KEY (room_key)
        REFERENCES dim_room(room_key)
);

CREATE TABLE fact_revenue (
    revenue_fact_id INT AUTO_INCREMENT PRIMARY KEY,
    date_key INT NOT NULL,
    member_key INT NOT NULL,
    plan_key INT NOT NULL,
    branch_key INT NOT NULL,
    payment_amount DECIMAL(10,2) NOT NULL,
    payment_count INT NOT NULL,
    CONSTRAINT fk_fact_revenue_date
        FOREIGN KEY (date_key)
        REFERENCES dim_date(date_key),
    CONSTRAINT fk_fact_revenue_member
        FOREIGN KEY (member_key)
        REFERENCES dim_member(member_key),
    CONSTRAINT fk_fact_revenue_plan
        FOREIGN KEY (plan_key)
        REFERENCES dim_membership_plan(plan_key),
    CONSTRAINT fk_fact_revenue_branch
        FOREIGN KEY (branch_key)
        REFERENCES dim_branch(branch_key)
);