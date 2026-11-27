-- Справочники из раздела «Описание таблиц постоянной информации» отчёта.
BEGIN;
SET LOCAL client_min_messages = warning;

CREATE TABLE IF NOT EXISTS wrap_coefficient (
    angle_deg numeric PRIMARY KEY,
    c1 numeric NOT NULL CHECK (c1 > 0)
);

CREATE TABLE IF NOT EXISTS speed_coefficient (
    speed_m_s numeric PRIMARY KEY,
    c2 numeric NOT NULL CHECK (c2 > 0)
);

CREATE TABLE IF NOT EXISTS belt_profile (
    profile text PRIMARY KEY,
    belt_type text NOT NULL CHECK (belt_type IN ('normal', 'narrow')),
    q_kg_m numeric NOT NULL CHECK (q_kg_m > 0)
);

CREATE TABLE IF NOT EXISTS machine_type (
    id integer PRIMARY KEY,
    name text UNIQUE NOT NULL
);

CREATE TABLE IF NOT EXISTS engine_type (
    code text PRIMARY KEY
);

CREATE TABLE IF NOT EXISTS work_coefficient (
    machine_id integer REFERENCES machine_type(id),
    engine_code text REFERENCES engine_type(code),
    c3 numeric NOT NULL CHECK (c3 > 0),
    PRIMARY KEY (machine_id, engine_code)
);

-- Таблица 1 отчёта (табл. 1.6 методички).
INSERT INTO wrap_coefficient VALUES
    (110, 0.79),
    (120, 0.82),
    (130, 0.85),
    (140, 0.88),
    (150, 0.91),
    (160, 0.94),
    (170, 0.97),
    (180, 1.0)
ON CONFLICT DO NOTHING;

-- Таблица 2 отчёта (табл. 2.5 методички).
INSERT INTO speed_coefficient VALUES
    (5, 1.04),
    (10, 1.00),
    (15, 0.94),
    (20, 0.85),
    (25, 0.74),
    (30, 0.60)
ON CONFLICT DO NOTHING;

-- Таблица 3 отчёта (табл. 2.1 методички).
INSERT INTO belt_profile VALUES
    ('О', 'normal', 0.061),
    ('А', 'normal', 0.105),
    ('Б', 'normal', 0.178),
    ('В', 'normal', 0.300),
    ('УО', 'narrow', 0.069),
    ('УА', 'narrow', 0.118),
    ('УБ', 'narrow', 0.196),
    ('УВ', 'narrow', 0.363)
ON CONFLICT DO NOTHING;

-- Таблица 4 отчёта (табл. 1.8 методички, работа в одну смену).
INSERT INTO machine_type VALUES
    (1, 'Ленточные транспортеры'),
    (2, 'Токарные станки с непрерывным процессом резания'),
    (3, 'Сверлильные станки с непрерывным процессом резания'),
    (4, 'Шлифовальные станки с непрерывным процессом резания'),
    (5, 'Пластинчатые транспортеры'),
    (6, 'Станки-автоматы'),
    (7, 'Фрезерные станки'),
    (8, 'Зубофрезерные станки'),
    (9, 'Револьверные станки'),
    (10, 'Реверсивные приводы'),
    (11, 'Строгальные станки'),
    (12, 'Долбежные станки'),
    (13, 'Зубодолбежные станки'),
    (14, 'Винтовые транспортеры'),
    (15, 'Скребковые транспортеры'),
    (16, 'Элеваторы'),
    (17, 'Винтовые прессы с относительно тяжелыми маховиками'),
    (18, 'Эксцентриковые прессы с относительно тяжелыми маховиками'),
    (19, 'Подъемники'),
    (20, 'Винтовые прессы с относительно легкими маховиками'),
    (21, 'Эксцентриковые прессы с относительно легкими маховиками'),
    (22, 'Ножницы'),
    (23, 'Молоты'),
    (24, 'Бегуны'),
    (25, 'Мельницы')
ON CONFLICT DO NOTHING;

INSERT INTO engine_type VALUES ('I'), ('II') ON CONFLICT DO NOTHING;

INSERT INTO work_coefficient VALUES
    (1, 'I', 1.0),
    (1, 'II', 0.9),
    (2, 'I', 1.0),
    (2, 'II', 0.9),
    (3, 'I', 1.0),
    (3, 'II', 0.9),
    (4, 'I', 1.0),
    (4, 'II', 0.9),
    (5, 'I', 0.9),
    (5, 'II', 0.8),
    (6, 'I', 0.9),
    (6, 'II', 0.8),
    (7, 'I', 0.9),
    (7, 'II', 0.8),
    (8, 'I', 0.9),
    (8, 'II', 0.8),
    (9, 'I', 0.9),
    (9, 'II', 0.8),
    (10, 'I', 0.8),
    (10, 'II', 0.7),
    (11, 'I', 0.8),
    (11, 'II', 0.7),
    (12, 'I', 0.8),
    (12, 'II', 0.7),
    (13, 'I', 0.8),
    (13, 'II', 0.7),
    (14, 'I', 0.8),
    (14, 'II', 0.7),
    (15, 'I', 0.8),
    (15, 'II', 0.7),
    (16, 'I', 0.8),
    (16, 'II', 0.7),
    (17, 'I', 0.8),
    (17, 'II', 0.7),
    (18, 'I', 0.8),
    (18, 'II', 0.7),
    (19, 'I', 0.7),
    (19, 'II', 0.6),
    (20, 'I', 0.7),
    (20, 'II', 0.6),
    (21, 'I', 0.7),
    (21, 'II', 0.6),
    (22, 'I', 0.7),
    (22, 'II', 0.6),
    (23, 'I', 0.7),
    (23, 'II', 0.6),
    (24, 'I', 0.7),
    (24, 'II', 0.6),
    (25, 'I', 0.7),
    (25, 'II', 0.6)
ON CONFLICT DO NOTHING;

COMMIT;
