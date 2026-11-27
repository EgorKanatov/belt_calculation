import subprocess
from decimal import Decimal
from math import atan, ceil, degrees, radians, sin, tan


# Исходные данные специалиста
NORMAL = {
    "profile": "А",
    "alpha": Decimal("155"),       # α₁, градусы
    "speed": Decimal("12.5"),      # v, м/с
    "force": Decimal("300"),       # F, Н
    "area": Decimal("81"),         # S₁, мм²
    "machine": 1,                 # Ленточный транспортер
    "engine": "I",
    "chi": Decimal("0.2"),         # χ = 1 при автоматическом натяжении
    "sigma_f0": Decimal("1.67"),   # [σF]₀, МПа
    "sigma0": Decimal("1.4"),      # σ₀, МПа, для общего назначения
}

NARROW = {
    "profile": "УА",
    "alpha": Decimal("140"),       # α₁, градусы
    "speed": Decimal("20"),        # v, м/с
    "force": Decimal("600"),       # F, Н
    "area": Decimal("93"),         # S₁, мм²
    "machine": 7,                 # Фрезерный станок
    "engine": "I",
    "chi": Decimal("0.2"),
    "sigma_f0": Decimal("3.84"),   # [σF]₀, МПа
    "phi": Decimal("0.75"),        # φ₀
    "c_l": Decimal("1"),           # Cₗ
    "delta_sigma": Decimal("0.416"),  # Δ[σF]₀, МПа
}


def query(sql, **params):
    """Выполнить SELECT через клиент PostgreSQL и вернуть строки."""
    command = ["psql", "-X", "-w", "-qAt", "-F", "\t", "-v", "ON_ERROR_STOP=1"]
    for name, value in params.items():
        command.extend(["-v", f"{name}={value}"])

    result = subprocess.run(
        command, input=sql + "\n", capture_output=True, encoding="utf-8"
    )
    if result.returncode != 0:
        raise RuntimeError(result.stderr.strip())
    return [line.split("\t") for line in result.stdout.splitlines()]


def table_coefficient(table, key, coefficient, value):
    # Имена таблиц и столбцов заданы в коде, значение передаётся параметром.
    [(low, high)] = query(f"SELECT min({key}), max({key}) FROM {table};")
    if not low:
        raise RuntimeError(f"Справочник {table} пуст.")
    if not Decimal(low) <= value <= Decimal(high):
        raise ValueError(f"{coefficient.upper()} в справочнике задан для диапазона {low}–{high}, получено {value}.")

    rows = query(
        f"""
        SELECT {key}, {coefficient} FROM {table}
        WHERE {key} IN (
            (SELECT max({key}) FROM {table} WHERE {key} <= :'value'::numeric),
            (SELECT min({key}) FROM {table} WHERE {key} >= :'value'::numeric)
        )
        ORDER BY {key};
        """,
        value=value,
    )
    x1, y1 = map(Decimal, rows[0])
    if len(rows) == 1:
        return y1

    # Линейная интерполяция между соседними ключами.
    x2, y2 = map(Decimal, rows[1])
    return y1 + (y2 - y1) * (value - x1) / (x2 - x1)


def calculate(data, belt_type):
    narrow = belt_type == "narrow"
    alpha = data["alpha"]
    speed = data["speed"]
    force = data["force"]
    area = data["area"]
    chi = data["chi"]
    sigma_f0 = data["sigma_f0"]

    if min(speed, force, area, sigma_f0) <= 0:
        raise ValueError("v, F, S₁ и [σF]₀ должны быть положительными.")
    if chi != 1 and not Decimal("0.1") <= chi <= Decimal("0.25"):
        raise ValueError("χ должен быть от 0,1 до 0,25 или равен 1.")

    c1 = table_coefficient("wrap_coefficient", "angle_deg", "c1", alpha)
    work_rows = query(
        "SELECT c3 FROM work_coefficient WHERE machine_id = :'machine'::integer AND engine_code = :'engine';",
        machine=data["machine"],
        engine=data["engine"],
    )
    if not work_rows:
        raise ValueError("В справочнике C₃ нет заданной пары машины и двигателя.")
    c3 = Decimal(work_rows[0][0])

    profile_rows = query(
        "SELECT q_kg_m FROM belt_profile WHERE profile = :'profile' AND belt_type = :'belt_type';",
        profile=data["profile"],
        belt_type=belt_type,
    )
    if not profile_rows:
        raise ValueError(f"Профиль {data['profile']} отсутствует в справочнике для выбранного типа ремня.")
    q = Decimal(profile_rows[0][0])

    # 1. Допускаемое полезное напряжение [σF].
    if narrow:
        phi = data["phi"]
        c_l = data["c_l"]
        delta_sigma = data["delta_sigma"]
        if not Decimal("0.65") <= phi <= Decimal("0.85"):
            raise ValueError("φ₀ должен быть от 0,65 до 0,85.")
        if c_l <= 0 or sigma_f0 + delta_sigma <= 0:
            raise ValueError("Cₗ и сумма [σF]₀ + Δ[σF]₀ должны быть положительными.")
        sigma_f = (sigma_f0 + delta_sigma) * c1 * c3 * c_l  # (2.6), z85
    else:
        c2 = Decimal(1) if chi == 1 else table_coefficient(
            "speed_coefficient", "speed_m_s", "c2", speed
        )
        sigma_f = sigma_f0 * c1 * c2 * c3  # (2.5), z82

    # 2. Число ремней Z
    required_belts = force / (area * sigma_f)  # (2.8), z69
    z = ceil(required_belts)

    # 3. Начальное напряжение σ₀
    if narrow:
        sigma0 = force / (2 * phi * c1 * c3 * area * z)  # (2.13), z58
    else:
        sigma0 = data["sigma0"]
        if sigma0 <= 0:
            raise ValueError("σ₀ должно быть положительным.")

    # 4. Начальное натяжение и усилие на вал.
    q0 = (sigma0 * area + (1 - chi) * q * speed**2) * z  # (2.15)
    double_tension = 2 * sigma0 * area * z
    r = float(double_tension) * sin(radians(float(alpha / 2)))  # (2.17)

    # 5. Угол между ветвями ремня и тангенс угла отклонения.
    gamma = 180 - alpha  # (1.17)
    tg_theta = float(force / double_tension) * tan(radians(float(gamma / 2)))  # (2.19)
    theta = degrees(atan(tg_theta))

    print(f"Профиль {data['profile']}")
    print(f"C₁ = {c1:.6f}, C₃ = {c3:g}, q = {q:g} кг/м")
    if not narrow:
        print(f"C₂ = {c2:.6f}")
    print(f"[σF] = {sigma_f:.6f} МПа")
    print(f"F / (S₁ · [σF]) = {required_belts:.6f}, Z = {z}")
    print(f"σ₀ = {sigma0:.6f} МПа")
    print(f"Q₀ = {q0:.6f} Н")
    print(f"R ≈ {r:.6f} Н")
    print(f"γ₁ = {gamma:g}°")
    print(f"tg θ = {tg_theta:.8f}")
    print(f"θ = {theta:.6f}°")


def main():
    print("1. Нормальный клиновой ремень")
    print("2. Узкий клиновой ремень")
    choice = input("Выберите тип ремня (1 или 2): ").strip()
    if choice == "1":
        calculate(NORMAL, "normal")
    elif choice == "2":
        calculate(NARROW, "narrow")
    else:
        raise ValueError("Выберите 1 для нормального ремня или 2 для узкого.")


if __name__ == "__main__":
    try:
        main()
    except (EOFError, KeyboardInterrupt):
        print("\nРасчёт завершён.")
    except (RuntimeError, OSError, ArithmeticError, ValueError) as error:
        raise SystemExit(f"Ошибка расчёта: {error}")
