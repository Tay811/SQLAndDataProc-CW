USE fitness_club_oltp;

CREATE TABLE members (
    member_id INT AUTO_INCREMENT PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    gender VARCHAR(20),
    birth_date DATE,
    email VARCHAR(150) UNIQUE NOT NULL,
    phone VARCHAR(30),
    city VARCHAR(100),
    address VARCHAR(255),
    registration_date DATE NOT NULL
);

CREATE TABLE membership_plans (
    plan_id INT AUTO_INCREMENT PRIMARY KEY,
    plan_name VARCHAR(100) NOT NULL,
    duration_months INT NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    access_level VARCHAR(50)
);

CREATE TABLE club_branches (
    branch_id INT AUTO_INCREMENT PRIMARY KEY,
    branch_name VARCHAR(100) NOT NULL,
    city VARCHAR(100) NOT NULL,
    address VARCHAR(255) NOT NULL
);

CREATE TABLE rooms (
    room_id INT AUTO_INCREMENT PRIMARY KEY,
    branch_id INT NOT NULL,
    room_name VARCHAR(100) NOT NULL,
    capacity INT NOT NULL,
    CONSTRAINT chk_room_capacity CHECK (capacity > 0),
    CONSTRAINT fk_rooms_branch
        FOREIGN KEY (branch_id) REFERENCES club_branches(branch_id)
);

CREATE TABLE trainers (
    trainer_id INT AUTO_INCREMENT PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    specialization VARCHAR(100),
    email VARCHAR(150) UNIQUE NOT NULL,
    phone VARCHAR(30),
    hire_date DATE NOT NULL
);

CREATE TABLE fitness_classes (
    class_id INT AUTO_INCREMENT PRIMARY KEY,
    class_name VARCHAR(100) NOT NULL,
    class_type VARCHAR(100),
    difficulty_level VARCHAR(50),
    duration_minutes INT NOT NULL
);

CREATE TABLE member_memberships (
    member_membership_id INT AUTO_INCREMENT PRIMARY KEY,
    member_id INT NOT NULL,
    plan_id INT NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    status VARCHAR(50) NOT NULL,
    CONSTRAINT fk_member_memberships_member
        FOREIGN KEY (member_id) REFERENCES members(member_id),
    CONSTRAINT fk_member_memberships_plan
        FOREIGN KEY (plan_id) REFERENCES membership_plans(plan_id)
);

CREATE TABLE class_schedule (
    schedule_id INT AUTO_INCREMENT PRIMARY KEY,
    class_id INT NOT NULL,
    trainer_id INT NOT NULL,
    room_id INT NOT NULL,
    start_datetime DATETIME NOT NULL,
    end_datetime DATETIME NOT NULL,
    CONSTRAINT fk_class_schedule_class
        FOREIGN KEY (class_id) REFERENCES fitness_classes(class_id),
    CONSTRAINT fk_class_schedule_trainer
        FOREIGN KEY (trainer_id) REFERENCES trainers(trainer_id),
    CONSTRAINT fk_class_schedule_room
        FOREIGN KEY (room_id) REFERENCES rooms(room_id)
);

CREATE TABLE attendance (
    attendance_id INT AUTO_INCREMENT PRIMARY KEY,
    member_id INT NOT NULL,
    schedule_id INT NOT NULL,
    attendance_status VARCHAR(50) NOT NULL,
    check_in_time DATETIME,
    CONSTRAINT fk_attendance_member
        FOREIGN KEY (member_id) REFERENCES members(member_id),
    CONSTRAINT fk_attendance_schedule
        FOREIGN KEY (schedule_id) REFERENCES class_schedule(schedule_id),
    CONSTRAINT uq_attendance_member_schedule
        UNIQUE (member_id, schedule_id)
);

CREATE TABLE payments (
    payment_id INT AUTO_INCREMENT PRIMARY KEY,
    member_membership_id INT NOT NULL,
    payment_date DATE NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    payment_method VARCHAR(50) NOT NULL,
    payment_status VARCHAR(50) NOT NULL,
    CONSTRAINT chk_payment_amount CHECK (amount > 0),
    CONSTRAINT fk_payments_member_membership
        FOREIGN KEY (member_membership_id)
        REFERENCES member_memberships(member_membership_id)
);