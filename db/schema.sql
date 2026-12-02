-- School Platform: relational schema for Cloud SQL (PostgreSQL 15+).
-- Login stays in Firebase Authentication; users.firebase_uid links a row to that login.

CREATE TABLE schools (
    id            BIGSERIAL PRIMARY KEY,
    code          VARCHAR(12)  NOT NULL UNIQUE,          -- for example GRE482
    name          VARCHAR(200) NOT NULL,
    city          VARCHAR(100),
    plan          VARCHAR(20)  NOT NULL DEFAULT 'Growth' CHECK (plan IN ('Essential','Growth','Premium')),
    student_limit INTEGER      NOT NULL DEFAULT 0,
    active        BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT now()
);

-- One row per person who can sign in (every role).
CREATE TABLE users (
    id            BIGSERIAL PRIMARY KEY,
    firebase_uid  VARCHAR(128) NOT NULL UNIQUE,
    school_id     BIGINT REFERENCES schools(id) ON DELETE CASCADE,   -- NULL for the super admin
    role          VARCHAR(20)  NOT NULL CHECK (role IN ('superadmin','schoolAdmin','teacher','student','parent')),
    full_name     VARCHAR(200) NOT NULL,
    email         VARCHAR(254),
    phone         VARCHAR(30),
    active        BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX users_school_role_idx ON users (school_id, role);

CREATE TABLE school_admins (
    user_id     BIGINT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    designation VARCHAR(100)
);

CREATE TABLE teachers (
    user_id   BIGINT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    staff_no  VARCHAR(30),
    subject   VARCHAR(100),
    joined_on DATE
);

CREATE TABLE classes (
    id         BIGSERIAL PRIMARY KEY,
    school_id  BIGINT      NOT NULL REFERENCES schools(id) ON DELETE CASCADE,
    name       VARCHAR(50) NOT NULL,                  -- Class 8
    section    VARCHAR(10) NOT NULL DEFAULT '',       -- B
    year       VARCHAR(9)  NOT NULL,                  -- 2026-27
    UNIQUE (school_id, name, section, year)
);

CREATE TABLE students (
    user_id     BIGINT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    school_id   BIGINT NOT NULL REFERENCES schools(id) ON DELETE CASCADE,
    roll_no     VARCHAR(30) NOT NULL,
    class_id    BIGINT REFERENCES classes(id) ON DELETE SET NULL,
    date_of_birth DATE,
    UNIQUE (school_id, roll_no)
);
CREATE INDEX students_class_idx ON students (class_id);

-- A parent can have several children, and a child can have two parents.
CREATE TABLE parent_students (
    parent_id   BIGINT NOT NULL REFERENCES users(id)    ON DELETE CASCADE,
    student_id  BIGINT NOT NULL REFERENCES students(user_id) ON DELETE CASCADE,
    relation    VARCHAR(30),
    PRIMARY KEY (parent_id, student_id)
);

-- Which teacher teaches which subject to which class.
CREATE TABLE teacher_classes (
    teacher_id BIGINT NOT NULL REFERENCES teachers(user_id) ON DELETE CASCADE,
    class_id   BIGINT NOT NULL REFERENCES classes(id)       ON DELETE CASCADE,
    subject    VARCHAR(100) NOT NULL,
    PRIMARY KEY (teacher_id, class_id, subject)
);

CREATE TABLE attendance (
    id          BIGSERIAL PRIMARY KEY,
    student_id  BIGINT NOT NULL REFERENCES students(user_id) ON DELETE CASCADE,
    day         DATE   NOT NULL,
    status      VARCHAR(10) NOT NULL CHECK (status IN ('Present','Absent','Late')),
    marked_by   BIGINT REFERENCES users(id) ON DELETE SET NULL,
    UNIQUE (student_id, day)
);

CREATE TABLE homework (
    id          BIGSERIAL PRIMARY KEY,
    class_id    BIGINT NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
    teacher_id  BIGINT REFERENCES teachers(user_id) ON DELETE SET NULL,
    subject     VARCHAR(100) NOT NULL,
    task        TEXT NOT NULL,
    due_on      DATE,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE homework_status (
    homework_id BIGINT NOT NULL REFERENCES homework(id) ON DELETE CASCADE,
    student_id  BIGINT NOT NULL REFERENCES students(user_id) ON DELETE CASCADE,
    done_at     TIMESTAMPTZ,
    PRIMARY KEY (homework_id, student_id)
);

CREATE TABLE marks (
    id          BIGSERIAL PRIMARY KEY,
    student_id  BIGINT NOT NULL REFERENCES students(user_id) ON DELETE CASCADE,
    subject     VARCHAR(100) NOT NULL,
    exam        VARCHAR(100) NOT NULL,                 -- Unit test 1
    score       NUMERIC(5,2) NOT NULL CHECK (score >= 0),
    out_of      NUMERIC(5,2) NOT NULL DEFAULT 100 CHECK (out_of > 0),
    entered_by  BIGINT REFERENCES users(id) ON DELETE SET NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (student_id, subject, exam)
);

-- What teachers, students and parents do (feeds the admin Activity page).
CREATE TABLE activity_log (
    id         BIGSERIAL PRIMARY KEY,
    school_id  BIGINT NOT NULL REFERENCES schools(id) ON DELETE CASCADE,
    user_id    BIGINT REFERENCES users(id) ON DELETE SET NULL,
    role       VARCHAR(20) NOT NULL,
    action     VARCHAR(200) NOT NULL,
    detail     TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX activity_school_time_idx ON activity_log (school_id, created_at DESC);
