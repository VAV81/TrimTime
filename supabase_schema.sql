-- Создание таблиц для TrimTime

-- Таблица мастеров
CREATE TABLE barbers (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    specialization VARCHAR(255),
    phone VARCHAR(20),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Таблица клиентов
CREATE TABLE clients (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    phone VARCHAR(20) NOT NULL,
    email VARCHAR(255),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Таблица услуг мастеров
CREATE TABLE services (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    barber_id UUID REFERENCES barbers(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    price INTEGER NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Таблица записей
CREATE TABLE appointments (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    client_id UUID REFERENCES clients(id) ON DELETE CASCADE,
    barber_id UUID REFERENCES barbers(id) ON DELETE CASCADE,
    date_time TIMESTAMP WITH TIME ZONE NOT NULL,
    service VARCHAR(255),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Создание индексов для оптимизации
CREATE INDEX idx_appointments_client_id ON appointments(client_id);
CREATE INDEX idx_appointments_barber_id ON appointments(barber_id);
CREATE INDEX idx_appointments_date_time ON appointments(date_time);
CREATE INDEX idx_services_barber_id ON services(barber_id);

-- Добавление тестовых данных
INSERT INTO barbers (name, specialization, phone) VALUES
('Анна Петрова', 'Женские стрижки', '+7(999)123-45-67'),
('Дмитрий Сидоров', 'Мужские стрижки', '+7(999)234-56-78'),
('Елена Козлова', 'Окрашивание', '+7(999)345-67-89');

INSERT INTO services (barber_id, name, price) VALUES
((SELECT id FROM barbers WHERE name = 'Анна Петрова'), 'Женская стрижка', 2000),
((SELECT id FROM barbers WHERE name = 'Анна Петрова'), 'Укладка', 1500),
((SELECT id FROM barbers WHERE name = 'Дмитрий Сидоров'), 'Мужская стрижка', 1200),
((SELECT id FROM barbers WHERE name = 'Дмитрий Сидоров'), 'Бритье', 800),
((SELECT id FROM barbers WHERE name = 'Елена Козлова'), 'Окрашивание', 3500),
((SELECT id FROM barbers WHERE name = 'Елена Козлова'), 'Мелирование', 4000);
